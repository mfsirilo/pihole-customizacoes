#!/usr/bin/env python3
# -*- coding: utf-8 -*-
# Cronjob script to execute schedules created from groups-schedules.lp UI
# Add this to crontab: * * * * * root /usr/bin/python3 /opt/pihole/pihole-scheduler.py >> /var/log/pihole-schedules.log 2>&1

import json
import sqlite3
import datetime
import os
import subprocess
import sys

# Paths on Pi-hole V6
JSON_FILE = '/etc/pihole/pihole-schedules.json'
DB_FILE = '/etc/pihole/gravity.db'

def main():
    if not os.path.exists(JSON_FILE):
        print(f"[{datetime.datetime.now()}] Config file {JSON_FILE} not found. Exiting.")
        sys.exit(0)

    try:
        with open(JSON_FILE, 'r') as f:
            data = json.load(f)
    except Exception as e:
        print(f"[{datetime.datetime.now()}] Failed to read JSON: {e}")
        sys.exit(1)
        
    schedules = data.get('schedules', [])
    if not schedules:
        sys.exit(0)
        
    now = datetime.datetime.now()
    # Python isoweekday: 1=Mon, 7=Sun. Our UI uses: 0=Sun, 1=Mon, ..., 6=Sat
    current_day = now.isoweekday() % 7 
    current_time_str = now.strftime('%H:%M')

    desired_states = {} # map domain_id -> boolean (target state)

    for sch in schedules:
        is_active_time = False
        
        if sch.get('active', True):
            days = sch.get('days_of_week', [])
            start = sch.get('start_time', '00:00')
            end = sch.get('end_time', '00:00')
            
            is_active_day = current_day in days
            
            if is_active_day:
                if start < end:
                    # Normal interval
                    is_active_time = (start <= current_time_str < end)
                elif start > end:
                    # Crosses midnight (e.g. 22:00 to 07:00)
                    is_active_time = (current_time_str >= start) or (current_time_str < end)
                else:
                    # 24hs if start == end
                    is_active_time = True
                    
        domains = sch.get('domains', [])
        
        # Determine for these domains if they should be enabled (active schedule) or disabled
        # If multiple schedules conflict, the last one evaluated determines the final state logic
        # You could modify this to: if ANY schedule wants it blocked, then block.
        for d in domains:
            if is_active_time:
                desired_states[d] = True
            else:
                if d not in desired_states:
                    desired_states[d] = False

    if not desired_states:
        sys.exit(0)

    # 3. Apply changes to gravity.db
    if not os.path.exists(DB_FILE):
        print(f"[{datetime.datetime.now()}] DB file {DB_FILE} not found. Exiting.")
        sys.exit(1)

    changes_made = 0
    try:
        conn = sqlite3.connect(DB_FILE)
        cursor = conn.cursor()
        
        for domain_id, should_be_enabled in desired_states.items():
            target_val = 1 if should_be_enabled else 0
            
            # Check current value to avoid unnecessary updates
            cursor.execute("SELECT enabled FROM domainlist WHERE id=?", (domain_id,))
            row = cursor.fetchone()
            if row:
                current_val = row[0]
                if current_val != target_val:
                    cursor.execute("UPDATE domainlist SET enabled=?, date_modified=(strftime('%s','now')) WHERE id=?", (target_val, domain_id))
                    changes_made += 1
                    status_str = "ENABLED" if target_val else "DISABLED"
                    print(f"[{datetime.datetime.now()}] Schedule auto-update: {status_str} rule ID {domain_id}")
                    
        conn.commit()
        conn.close()
    except Exception as e:
        print(f"[{datetime.datetime.now()}] Database error: {e}")
        sys.exit(1)
        
    if changes_made > 0:
        print(f"[{datetime.datetime.now()}] Applied {changes_made} changes. Reloading DNS lists...")
        try:
            # Pi-hole v6: recarrega as listas sem limpar o cache nem reiniciar o DNS
            subprocess.run(["pihole", "reloadlists"], check=False)
        except Exception as e:
             print(f"[{datetime.datetime.now()}] Failed to restart DNS: {e}")

if __name__ == "__main__":
    main()
