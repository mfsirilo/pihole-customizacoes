<? --[[
*  Pi-hole: A black hole for Internet advertisements
*  (c) 2017 Pi-hole, LLC (https://pi-hole.net)
*  Network-wide ad blocking via your own hardware.
*
*  This file is copyright under the latest version of the EUPL.
*  Please see LICENSE file for your rights under this license.
]]--

local function urldecode(str)
    str = string.gsub(str, "+", " ")
    str = string.gsub(str, "%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
    str = string.gsub(str, "\r\n", "\n")
    return str
end

local function escapeHtml(str)
    if not str then return "" end
    str = string.gsub(str, "&", "&amp;")
    str = string.gsub(str, "<", "&lt;")
    str = string.gsub(str, ">", "&gt;")
    str = string.gsub(str, '"', "&quot;")
    str = string.gsub(str, "'", "&#39;")
    return str
end

-- Handle AJAX GET requests (actions)
local query_string = mg.request_info.query_string or ""
local action = urldecode(query_string:match("action=([^&]*)") or "")
local user = urldecode(query_string:match("user=([^&]*)") or "")

local json_response = ""

-- wgstatus: live handshake data per peer (no 'user' param needed)
if action == "wgstatus" then
    if not mg.request_info.is_authenticated then
        json_response = '{"error":"Not authorized."}'
    else
        local now = os.time()
        local parts = {}
        local wg_cmd = io.popen("sudo wg show wg0 dump 2>/dev/null")
        if wg_cmd then
            local raw = wg_cmd:read("*a")
            wg_cmd:close()
            local line_num = 0
            for line in raw:gmatch("[^\n]+") do
                line_num = line_num + 1
                if line_num > 1 then
                    local fields = {}
                    for f in line:gmatch("%S+") do table.insert(fields, f) end
                    if #fields >= 5 then
                        local ip = (fields[4] or ""):match("([%d%.]+)/") or ""
                        local last_hs = tonumber(fields[5]) or 0
                        if ip ~= "" then
                            local online = (last_hs > 0) and (now - last_hs < 180)
                            local ago = (last_hs > 0) and (now - last_hs) or -1
                            local o = online and "true" or "false"
                            table.insert(parts, '"' .. ip .. '":{"online":' .. o .. ',"ago":' .. tostring(ago) .. '}')
                        end
                    end
                end
            end
        end
        json_response = '{' .. table.concat(parts, ',') .. '}'
    end
?>
<?=json_response?>
<?
    return
end

if action ~= "" and user ~= "" then
    if not mg.request_info.is_authenticated then
        json_response = '{"status":"error", "message":"Not authorized."}'
    elseif not user:match("^[a-zA-Z0-9_%-]+$") then
        json_response = '{"status":"error", "message":"Invalid client name."}'
    else
        if action == "disable" and user then
            local f = io.popen("cd /tmp && sudo pivpn -off " .. user .. " 2>/dev/null")
            local out = f:read("*a")
            local success = f:close()
            if success then
                json_response = '{"status":"success", "message":"User ' .. user .. ' disabled."}'
            else
                json_response = '{"status":"error", "message":"Failed to disable: ' .. escapeHtml(out):gsub("\n", " ") .. '"}'
            end
        elseif action == "enable" and user then
            local f = io.popen("cd /tmp && sudo pivpn -on " .. user .. " 2>/dev/null")
            local out = f:read("*a")
            local success = f:close()
            if success then
                json_response = '{"status":"success", "message":"User ' .. user .. ' enabled."}'
            else
                json_response = '{"status":"error", "message":"Failed to enable: ' .. escapeHtml(out):gsub("\n", " ") .. '"}'
            end
        elseif action == "remove" and user then
            local f = io.popen("cd /tmp && echo 'y' | sudo pivpn -r " .. user .. " 2>/dev/null")
            local out = f:read("*a")
            local success = f:close()
            if success then
                json_response = '{"status":"success", "message":"User ' .. user .. ' removed."}'
            else
                json_response = '{"status":"error", "message":"Failed to remove: ' .. escapeHtml(out):gsub("\n", " ") .. '"}'
            end
        elseif action == "add" and user then
            local f = io.popen("cd /tmp && echo '' | sudo pivpn -a -n " .. user .. " 2>/dev/null")
            local out = f:read("*a")
            local success = f:close()
            if success then
                json_response = '{"status":"success", "message":"User ' .. user .. ' successfully created!"}'
            else
                json_response = '{"status":"error", "message":"Failed to create user: ' .. escapeHtml(out):gsub("\n", " ") .. '"}'
            end
        elseif action == "config" and user then
            local debug_f = io.popen("whoami")
            local who = debug_f:read("*a")
            debug_f:close()
            who = who:gsub("\n", "")
            
            local conf_cmd = io.popen("sudo /usr/local/bin/wg-showconf " .. user .. " 2>/dev/null")
            if conf_cmd then
                local conf_content = conf_cmd:read("*a")
                conf_cmd:close()
                if string.find(conf_content, "%[Interface%]") then
                    json_response = '{"status":"success", "config":"' .. escapeHtml(conf_content):gsub("\n", "\\n") .. '"}'
                else
                    conf_content = conf_content:gsub("\"", "\\\""):gsub("%c", " ")
                    json_response = '{"status":"error", "message":"Cat Error (User: ' .. who .. '): ' .. conf_content .. '"}'
                end
            else
                json_response = '{"status":"error", "message":"Could not execute cat command (User: ' .. who .. ')."}'
            end
        elseif action == "qr" and user then
            local debug_f = io.popen("whoami")
            local who = debug_f:read("*a")
            debug_f:close()
            who = who:gsub("\n", "")

            local qr_cmd = io.popen("sudo qrencode -t SVG -r /etc/wireguard/configs/" .. user .. ".conf 2>/dev/null")
            if qr_cmd then
                local svg_content = qr_cmd:read("*a")
                qr_cmd:close()
                if string.find(svg_content, "<svg") then
                    svg_content = svg_content:gsub("\"", "\\\""):gsub("%c", "")
                    json_response = '{"status":"success", "qr_svg":"' .. svg_content .. '"}'
                else
                    svg_content = svg_content:gsub("\"", "\\\""):gsub("%c", " ")
                    json_response = '{"status":"error", "message":"QR Error (User: ' .. who .. '): ' .. svg_content .. '"}'
                end
            else
                json_response = '{"status":"error", "message":"Could not execute qrencode command (User: ' .. who .. ')."}'
            end
        else
            json_response = '{"status":"error", "message":"Invalid action or user parameters."}'
        end
    end
?>
<?=json_response?>
<?
    return
end

-- Only include the HTML header for GET requests
mg.include('scripts/lua/header_authenticated.lp','r')

-- Read PiVPN data for GET requests
local clients = {}
local pivpn_cmd = io.popen("sudo pivpn -c")
if pivpn_cmd then
    -- Skip header rows (Name, Remote IP, etc)
    local line_count = 0
    for line in pivpn_cmd:lines() do
        line_count = line_count + 1
        -- Skip the separator and header lines. PiVPN -c output format starts real data generally around line 4 for WireGuard
        if line_count > 3 and line ~= "" then
            -- Expected line (WG): Name  Remote IP  Virtual IP  Bytes Received  Bytes Sent  Last Seen
            -- Note: PiVPN -c output can be tricky depending on the version. Often fields are separated by multiple spaces.
            -- Using a simple regex to capture chunks separated by 2 or more spaces
            local name, remoteIP, virtualIP, recv, sent, lastSeen
            local cols = {}
            for col in string.gmatch(line, "(.-)[ ]%s+") do
                table.insert(cols, col:match("^%s*(.-)%s*$")) -- trim
            end
            -- Last column doesn't have trailing spaces usually, so we catch the rest
            local lastCol = string.match(line, ".*%s%s+(.*)$")
            if lastCol then
                table.insert(cols, lastCol:match("^%s*(.-)%s*$"))
            end

            if #cols >= 5 then
                name = cols[1]
                remoteIP = cols[2]
                virtualIP = cols[3]
                -- the rest varies if it's connected or not (Bytes Sent/Recv vs (not yet))
                lastSeen = cols[#cols] or "Unknown"
                if string.find(remoteIP, "%(not yet%)") then
                    remoteIP = "(not yet)"
                    virtualIP = cols[2]:match("(10%.%d+%.%d+%.%d+)") or ""
                    lastSeen = "(not yet)"
                end
                
                -- Check if user is disabled by looking at `pivpn -l` or checking keys
                -- A faster way is to see if it's prefixed with DISABLED in `pivpn -c` but WG might not show it there.
                clients[name] = {
                    name = name,
                    remoteIP = remoteIP,
                    virtualIP = virtualIP,
                    lastSeen = lastSeen,
                    enabled = true -- We will update this next
                }
            end
        end
    end
    pivpn_cmd:close()
end

-- Get enabled/disabled status from `pivpn -l` or keys
local list_cmd = io.popen("sudo pivpn -l")
if list_cmd then
    for line in list_cmd:lines() do
        -- PiVPN -l output varies by VPN type. For WireGuard: "[disabled]   clientname"
        local wg_disabled = string.match(line, "%[disabled%]%s+([^%s]+)")
        local ovpn_name, ovpn_disabled = string.match(line, ":%s*([^%s]+).*([Dd]isabled)")
        
        local disabled_name = wg_disabled or (ovpn_disabled and ovpn_name)
        if disabled_name then
             if clients[disabled_name] then
                 clients[disabled_name].enabled = false
             else
                 -- Client exists but no connection data (offline & disabled)
                 clients[disabled_name] = {
                     name = disabled_name,
                     remoteIP = "Offline",
                     virtualIP = "Unknown",
                     lastSeen = "Unknown",
                     enabled = false
                 }
             end
        end
    end
    list_cmd:close()
end

-- Collect into array to ease HTML rendering
local clients_array = {}
for k, v in pairs(clients) do
    if string.find(v.name, "WARNING") == nil and v.name ~= "Name" then
        table.insert(clients_array, v)
    end
end
table.sort(clients_array, function(a, b) return a.name < b.name end)

?>

<!-- UI Template -->
<div class="row">
    <div class="col-md-12">
        <div class="box box-info">
            <div class="box-header with-border">
                <h3 class="box-title">WireGuard VPN Management</h3>
                <div class="box-tools pull-right">
                    <button class="btn btn-primary" data-toggle="modal" data-target="#addUserModal" style="margin-right: 10px;">
                        <i class="fa fa-plus"></i> Add New Client
                    </button>
                    <button class="btn btn-box-tool" id="btnRefreshVPN">
                        <i class="fa fa-sync-alt"></i> Refresh
                    </button>
                </div>
            </div>
            
            <div class="box-body">
                <div id="vpnAlert" class="alert" style="display:none;"></div>
                
                <table class="table table-bordered table-striped" id="vpnClientsTable">
                    <thead>
                        <tr>
                            <th data-sortable style="cursor:pointer;white-space:nowrap">User / Peer Name</th>
                            <th data-sortable style="cursor:pointer;white-space:nowrap">Virtual IP</th>
                            <th data-sortable style="cursor:pointer;white-space:nowrap">Remote IP</th>
                            <th data-sortable style="cursor:pointer;white-space:nowrap">Last Seen</th>
                            <th data-sortable style="cursor:pointer;white-space:nowrap">Online Now</th>
                            <th data-sortable style="cursor:pointer;white-space:nowrap">Status</th>
                            <th>Actions</th>
                        </tr>
                    </thead>
                    <tbody>
                        <? for i, client in ipairs(clients_array) do ?>
                        <tr>
                            <td><strong><?=escapeHtml(client.name)?></strong></td>
                            <td><?=escapeHtml(client.virtualIP)?></td>
                            <td><?=escapeHtml(client.remoteIP)?></td>
                            <td><?=escapeHtml(client.lastSeen)?></td>
                            <td><span class="wg-online-status" data-virtualip="<?=escapeHtml(client.virtualIP)?>">—</span></td>
                            <td>
                                <? if client.enabled then ?>
                                    <span class="label label-success">Enabled</span>
                                <? else ?>
                                    <span class="label label-danger">Disabled</span>
                                <? end ?>
                            </td>
                            <td>
                                <div class="btn-group">
                                    <button class="btn btn-info btn-sm vpn-action-btn" data-action="qr" data-user="<?=escapeHtml(client.name)?>">
                                        <i class="fa fa-qrcode"></i> QR
                                    </button>
                                    <button class="btn btn-primary btn-sm vpn-action-btn" data-action="config" data-user="<?=escapeHtml(client.name)?>">
                                        <i class="fa fa-file-code"></i> Config
                                    </button>
                                    <? if client.enabled then ?>
                                        <button class="btn btn-warning btn-sm vpn-action-btn" data-action="disable" data-user="<?=escapeHtml(client.name)?>">
                                            <i class="fa fa-pause"></i> Disable
                                        </button>
                                    <? else ?>
                                        <button class="btn btn-success btn-sm vpn-action-btn" data-action="enable" data-user="<?=escapeHtml(client.name)?>">
                                            <i class="fa fa-play"></i> Enable
                                        </button>
                                    <? end ?>
                                    <button class="btn btn-danger btn-sm vpn-action-btn" data-action="remove" data-user="<?=escapeHtml(client.name)?>">
                                        <i class="fa fa-trash"></i> Remove
                                    </button>
                                </div>
                            </td>
                        </tr>
                        <? end ?>
                        <? if #clients_array == 0 then ?>
                        <tr>
                            <td colspan="7" class="text-center">No VPN clients found or `pivpn` command failed. (Did you add sudo permissions?)</td>
                        </tr>
                        <? end ?>
                    </tbody>
                </table>
            </div>
            
            <div class="box-footer">
                <small class="text-muted"><i class="fa fa-info-circle"></i> Requires the following in <code>/etc/sudoers</code> (via <code>sudo visudo</code>):<br>
                <code>pihole ALL=(ALL) NOPASSWD: /usr/local/bin/pivpn</code><br>
                <code>pihole ALL=(ALL) NOPASSWD: /usr/bin/cat /etc/wireguard/configs/*</code><br>
                <code>pihole ALL=(ALL) NOPASSWD: /usr/bin/qrencode</code></small>
            </div>
        </div>
    </div>
</div>

<!-- Add User Modal -->
<div class="modal fade" id="addUserModal" tabindex="-1" role="dialog" aria-labelledby="addUserModalLabel">
  <div class="modal-dialog" role="document">
    <div class="modal-content">
      <div class="modal-header">
        <button type="button" class="close" data-dismiss="modal" aria-label="Close"><span aria-hidden="true">&times;</span></button>
        <h4 class="modal-title" id="addUserModalLabel">Add New VPN Client</h4>
      </div>
      <div class="modal-body">
        <div class="form-group">
            <label for="newClientName">Client Name (No spaces or special characters)</label>
            <input type="text" class="form-control" id="newClientName" placeholder="e.g. jdoe_phone">
        </div>
      </div>
      <div class="modal-footer">
        <button type="button" class="btn btn-default" data-dismiss="modal">Cancel</button>
        <button type="button" class="btn btn-primary" id="btnConfirmAddUser">Create Client</button>
      </div>
    </div>
  </div>
</div>

<!-- Config Modal -->
<div class="modal fade" id="configModal" tabindex="-1" role="dialog" aria-labelledby="configModalLabel">
  <div class="modal-dialog" role="document">
    <div class="modal-content">
      <div class="modal-header">
        <button type="button" class="close" data-dismiss="modal" aria-label="Close"><span aria-hidden="true">&times;</span></button>
        <h4 class="modal-title" id="configModalLabel">WireGuard Configuration</h4>
      </div>
      <div class="modal-body">
        <p>WireGuard configuration for <strong id="configUserName"></strong>:</p>
        <pre id="configContent" style="white-space: pre-wrap; word-break: break-all; max-height: 400px; overflow-y: auto;"></pre>
      </div>
      <div class="modal-footer">
        <button type="button" class="btn btn-info" id="btnDownloadConfig"><i class="fa fa-download"></i> Download .conf</button>
        <button type="button" class="btn btn-default" data-dismiss="modal">Close</button>
      </div>
    </div>
  </div>
</div>

<!-- QR Code Modal -->
<div class="modal fade" id="qrModal" tabindex="-1" role="dialog" aria-labelledby="qrModalLabel">
  <div class="modal-dialog modal-sm" role="document">
    <div class="modal-content">
      <div class="modal-header">
        <button type="button" class="close" data-dismiss="modal" aria-label="Close"><span aria-hidden="true">&times;</span></button>
        <h4 class="modal-title" id="qrModalLabel">Client QR Code</h4>
      </div>
      <div class="modal-body text-center">
        <p>Scan with WireGuard App for <strong id="qrUserName"></strong></p>
        <div id="qrContent" style="margin: 0 auto; display: inline-block;"></div>
      </div>
      <div class="modal-footer">
        <button type="button" class="btn btn-default" data-dismiss="modal">Close</button>
      </div>
    </div>
  </div>
</div>

<script src="<?=pihole.fileversion('scripts/js/vpn.js')?>"></script>

<? mg.include('scripts/lua/footer.lp','r')?>
