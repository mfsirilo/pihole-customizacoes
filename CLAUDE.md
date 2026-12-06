# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Purpose

Backup of Pi-hole web admin customizations for the server at `/var/www/html/admin` (upstream: `pi-hole/web`). The `pihole -up` command resets that directory to upstream, so customizations are maintained here as a patch + new files.

## How It Works

There are two types of customizations:

- **`minha-customizacao.patch`** — a `git diff` of modifications to existing Pi-hole files (`queries.lp`, `scripts/js/queries.js`, `scripts/js/groups-domains.js`, `scripts/js/utils.js`, `scripts/lua/sidebar.lp`)
- **New files** (`vpn.lp`, `vpn.js`, `panic.lp`, `panic.js`, `groups-schedules.lp`, `groups-schedules.js`, `api_schedules.lp`, `schedules_backend.lp`) — copied directly to `/var/www/html/admin/` and `scripts/js/`

## After `pihole -up`

```bash
bash /root/restore-customizacao.sh
```

This script tries a plain `git apply` first; if that fails it fetches upstream tags and retries with `git apply --3way`. If the 3-way merge leaves conflicts it rolls the files back to upstream and aborts.

## Conflict Detection

`/root/check-pihole-patch.sh` runs daily via `/etc/cron.daily/pihole-patch-check` and writes status to `/var/lib/pihole-patch-status`. If a conflict is detected, a warning appears on the next SSH login (via `/etc/update-motd.d/99-pihole-patch-warn`).

## Updating This Repo After Modifying Customizations

```bash
git -C /var/www/html/admin diff > /root/pihole-customizacoes/minha-customizacao.patch
cp /var/www/html/admin/vpn.lp                    /root/pihole-customizacoes/
cp /var/www/html/admin/scripts/js/vpn.js         /root/pihole-customizacoes/
cp /var/www/html/admin/groups-schedules.lp       /root/pihole-customizacoes/
cp /var/www/html/admin/scripts/js/groups-schedules.js /root/pihole-customizacoes/
cp /var/www/html/admin/api_schedules.lp          /root/pihole-customizacoes/
cp /var/www/html/admin/schedules_backend.lp      /root/pihole-customizacoes/
cp /var/www/html/admin/panic.lp                  /root/pihole-customizacoes/
cp /var/www/html/admin/scripts/js/panic.js       /root/pihole-customizacoes/
cp /usr/local/bin/pihole-panic                   /root/pihole-customizacoes/
git -C /root/pihole-customizacoes add -A && git -C /root/pihole-customizacoes commit -m "atualiza customizações"
git -C /root/pihole-customizacoes push
```

## System Files Not in This Repo

These files live on the server but are not tracked here:
- `/root/restore-customizacao.sh` — restore script
- `/root/check-pihole-patch.sh` — conflict checker
- `/etc/cron.daily/pihole-patch-check` — daily cron trigger
- `/etc/update-motd.d/99-pihole-patch-warn` — SSH login warning
- `/etc/sudoers.d/pivpn-web` — sudo rules for the pihole web user
- `/usr/local/bin/wg-showconf` — wrapper script used by vpn.lp to read client configs (replaces wildcard sudo rule)
- `/usr/local/bin/pihole-panic` — CLI backend for Panic Mode (writes `/etc/pihole/pihole-panic.json` and `[PANIC]` rules in `gravity.db`)
- `/etc/sudoers.d/pihole-panic` — sudo rule allowing `pihole` to run `/usr/local/bin/pihole-panic`

## Sudoers (`/etc/sudoers.d/pivpn-web`)

Modern sudo rejects wildcards in command arguments, so `/usr/bin/cat /etc/wireguard/configs/*` was replaced with the wrapper script `wg-showconf`. Current rules:
```
pihole ALL=(ALL) NOPASSWD: /usr/local/bin/pivpn
pihole ALL=(ALL) NOPASSWD: /usr/local/bin/wg-showconf
pihole ALL=(ALL) NOPASSWD: /usr/bin/qrencode
pihole ALL=(ALL) NOPASSWD: /usr/bin/wg show wg0 dump
```

## VPN Page — Online Status Column

`vpn.lp` exposes a `?action=wgstatus` AJAX endpoint that runs `sudo wg show wg0 dump` and returns JSON keyed by virtual IP: `{"10.x.x.x": {"online": true/false, "ago": <seconds>}}`. The JS in `vpn.js` polls this every 10 seconds and updates the "Online Now" column without reloading the page. Polling is paused (`actionInFlight` flag) while disable/enable/remove/add actions are in flight.
