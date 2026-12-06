<?
if not mg.request_info.is_authenticated then
    mg.write('{"error": "Not authorized."}')
    return
end
-- Simple endpoint to Read/Write the schedules JSON file
local filename = "/etc/pihole/pihole-schedules.json"

if mg.request_info.request_method == "GET" then
    local qs = mg.request_info.query_string
    
    if qs and qs:find("action=save") and qs:find("payload=") then
        local b, e = qs:find("payload=")
        local payloadStr = qs:sub(e + 1)
        
        -- Decode URL component manually to avoid missing library issues
        payloadStr = payloadStr:gsub("+", " ")
        payloadStr = payloadStr:gsub("%%(%x%x)", function(h)
            return string.char(tonumber(h, 16))
        end)
        
        local file, err = io.open(filename, "w")
        if file then
            file:write(payloadStr)
            file:close()
            mg.write('{"success": true, "message": "Saved."}')
        else
            mg.write('{"success": false, "message": "Failed to open file for writing: ' .. tostring(err) .. '"}')
        end
        return
    end

    -- Ler o arquivo
    local file = io.open(filename, "r")
    if file then
        local content = file:read("*a")
        file:close()
        mg.write(content)
    else
        mg.write('{"schedules": []}')
    end
else
    mg.write('{"error": "Method not allowed. FTL blocking applied."}')
end
?>
