<?
if not mg.request_info.is_authenticated then
    mg.write('{"error": "Not authorized."}')
    return
end
-- Simple API endpoint to Read/Write the schedules JSON file
local filename = "/etc/pihole/pihole-schedules.json"

if mg.request_info.request_method == "GET" then
    -- Ler o arquivo
    local file = io.open(filename, "r")
    if file then
        local content = file:read("*a")
        file:close()
        mg.write(content)
    else
        mg.write('{"schedules": []}')
    end
elseif mg.request_info.request_method == "POST" or mg.request_info.request_method == "PUT" then
    -- Recebendo a nova string JSON do Client inteiro (Javascript processou as adicoes/exclusoes)
    local payload = mg.read()
    
    -- Salvar o arquivo
    local file, err = io.open(filename, "w")
    if file then
        file:write(payload)
        file:close()
        mg.write('{"success": true, "message": "Saved."}')
    else
        mg.write('{"success": false, "message": "Failed to open file for writing: ' .. tostring(err) .. '"}')
    end
else
    mg.write('{"error": "Method not allowed"}')
end
?>
