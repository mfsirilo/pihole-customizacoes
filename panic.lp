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

local function jsonEscape(str)
    if not str then return "" end
    str = str:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", " "):gsub("\r", " ")
    return str
end

local function shellQuote(str)
    return "'" .. str:gsub("'", "'\\''") .. "'"
end

local function runPanicCmd(args)
    local cmd = "sudo /usr/local/bin/pihole-panic " .. args .. " 2>&1"
    local f = io.popen(cmd)
    if not f then
        return '{"status":"error","message":"Falha ao executar comando pihole-panic."}'
    end
    local out = f:read("*a") or ""
    f:close()
    out = out:match("^%s*(.-)%s*$")
    if out:sub(1, 1) == "{" then
        return out
    end
    return '{"status":"error","message":"' .. jsonEscape(out ~= "" and out or "Resposta inesperada do backend.") .. '"}'
end

local query_string = mg.request_info.query_string or ""
local action = urldecode(query_string:match("action=([^&]*)") or "")

if action ~= "" then
    local json_response = ""
    if not mg.request_info.is_authenticated then
        json_response = '{"status":"error","message":"Not authorized."}'
    else
        if action == "status" then
            json_response = runPanicCmd("status")
        elseif action == "enable" then
            json_response = runPanicCmd("enable")
        elseif action == "disable" then
            json_response = runPanicCmd("disable")
        elseif action == "add" then
            local domain = urldecode(query_string:match("domain=([^&]*)") or "")
            if domain == "" then
                json_response = '{"status":"error","message":"Informe um domínio válido."}'
            else
                json_response = runPanicCmd("add " .. shellQuote(domain))
            end
        elseif action == "remove" then
            local domain = urldecode(query_string:match("domain=([^&]*)") or "")
            if domain == "" then
                json_response = '{"status":"error","message":"Domínio não informado."}'
            else
                json_response = runPanicCmd("remove " .. shellQuote(domain))
            end
        elseif action == "presets" then
            local google = query_string:match("google=([01])") or ""
            local internal = query_string:match("internal=([01])") or ""
            if google == "" or internal == "" then
                json_response = '{"status":"error","message":"Parâmetros de preset inválidos."}'
            else
                json_response = runPanicCmd("set-presets " .. google .. " " .. internal)
            end
        else
            json_response = '{"status":"error","message":"Ação inválida."}'
        end
    end
    mg.write(json_response)
    return
end

mg.include('scripts/lua/header_authenticated.lp', 'r')
?>

<!-- Title -->
<div class="page-header">
    <h1><i class="fa fa-exclamation-triangle text-red"></i> Modo Pânico (Panic Button)</h1>
</div>

<div id="panicAlert" class="alert" style="display: none;"></div>

<!-- Status & Main Panic Button -->
<div class="row">
    <div class="col-md-12">
        <div class="box box-danger" id="panic-status-box">
            <div class="box-header with-border">
                <h3 class="box-title">Controle de Emergência</h3>
                <div class="box-tools pull-right">
                    <button type="button" class="btn btn-sm btn-default" id="btnRefreshPanic">
                        <i class="fa fa-sync"></i> Atualizar Status
                    </button>
                </div>
            </div>
            <div class="box-body">
                <div id="panicBanner" class="callout callout-success">
                    <h4 id="panicBannerTitle"><i class="fa fa-shield-alt"></i> Modo Pânico DESATIVADO</h4>
                    <p id="panicBannerDesc">A filtragem normal do Pi-hole está em execução em todos os grupos.</p>
                </div>

                <div class="row" style="margin-top: 15px;">
                    <div class="col-md-8">
                        <p class="text-muted">
                            Quando ativado, o Modo Pânico aplica um bloqueio global (<code>.*</code>) em <strong>todos os grupos</strong> do Pi-hole,
                            suspende temporariamente as regras de whitelist normais e libera <strong>apenas</strong> os serviços marcados nos presets
                            (Google Essencial sem YouTube / Serviços Internos) e os domínios da Whitelist do Modo Pânico abaixo.
                            Ao desativar, tudo volta exatamente ao estado anterior.
                        </p>
                        <ul class="list-inline text-muted" style="margin-top: 8px;">
                            <li><strong>Grupos cobertos:</strong> <span id="panicGroupCount">-</span></li>
                            <li>&bull;</li>
                            <li><strong>Regras de whitelist normal suspensas:</strong> <span id="panicSuspendedCount">0</span></li>
                            <li>&bull;</li>
                            <li><strong>Ativado em:</strong> <span id="panicActivatedAt">-</span></li>
                        </ul>
                    </div>
                    <div class="col-md-4 text-right" style="padding-top: 10px;">
                        <button type="button" id="btnTogglePanic" class="btn btn-danger btn-lg btn-block" disabled>
                            <i class="fa fa-spinner fa-spin"></i> Carregando...
                        </button>
                    </div>
                </div>
            </div>
        </div>
    </div>
</div>

<!-- Presets & Panic Whitelist -->
<div class="row">
    <div class="col-md-5">
        <div class="box box-primary">
            <div class="box-header with-border">
                <h3 class="box-title"><i class="fa fa-sliders-h"></i> Tráfego Permitido (Presets)</h3>
            </div>
            <div class="box-body">
                <div class="form-group">
                    <div class="checkbox">
                        <label>
                            <input type="checkbox" id="presetGoogle" checked>
                            <strong>Google Essencial (sem YouTube)</strong>
                        </label>
                    </div>
                    <p class="help-block" style="margin-left: 20px;">
                        Libera Busca, Gmail, Drive, Maps, Android/Play e APIs essenciais (<code>google.com</code>, <code>google.com.br</code>,
                        <code>googleapis.com</code>, <code>gstatic.com</code>, <code>googleusercontent.com</code>, <code>gmail.com</code>,
                        <code>android.com</code>, <code>pki.goog</code>, <code>1e100.net</code>, <code>gvt1-3.com</code>).
                        <br><span class="text-red"><strong>YouTube permanece bloqueado</strong></span> (<code>youtube.com</code>, <code>youtu.be</code>, <code>googlevideo.com</code>, <code>ytimg.com</code>).
                    </p>
                </div>

                <div class="form-group">
                    <div class="checkbox">
                        <label>
                            <input type="checkbox" id="presetInternal" checked>
                            <strong>Serviços Internos</strong>
                        </label>
                    </div>
                    <p class="help-block" style="margin-left: 20px;">
                        Libera resolução local e interna (<code>*.local</code>, <code>*.lan</code>, <code>*.internal</code>,
                        <code>*.home.arpa</code>, <code>*.in-addr.arpa</code>, <code>*.ip6.arpa</code>,
                        <code>pi.hole</code> e hostnames locais sem ponto).
                    </p>
                </div>

                <button type="button" id="btnSavePresets" class="btn btn-primary">
                    <i class="fa fa-save"></i> Salvar Presets
                </button>
            </div>
        </div>
    </div>

    <div class="col-md-7">
        <div class="box box-success">
            <div class="box-header with-border">
                <h3 class="box-title"><i class="fa fa-check-circle"></i> Whitelist do Modo Pânico</h3>
            </div>
            <div class="box-body">
                <form id="panicWhitelistForm" class="form-inline" style="margin-bottom: 15px;" autocomplete="off">
                    <div class="input-group" style="width: 100%;">
                        <input type="text" id="panicDomainInput" class="form-control" placeholder="Ex: whatsapp.net, gov.br ou regex:^exemplo\.com$">
                        <span class="input-group-btn">
                            <button type="submit" id="btnAddPanicDomain" class="btn btn-success">
                                <i class="fa fa-plus"></i> Adicionar
                            </button>
                        </span>
                    </div>
                    <small class="text-muted">
                        Domínios normais liberam automaticamente o domínio raiz e todos os subdomínios (ex.: <code>whatsapp.net</code> libera <code>web.whatsapp.com</code>? Para esse caso adicione também <code>whatsapp.com</code>).
                        Para expressões regulares personalizadas, use o prefixo <code>regex:</code>.
                    </small>
                </form>

                <div class="table-responsive">
                    <table class="table table-striped table-bordered" id="panicWhitelistTable">
                        <thead>
                            <tr>
                                <th>Domínio / Regra</th>
                                <th style="width: 110px;">Ação</th>
                            </tr>
                        </thead>
                        <tbody>
                            <tr>
                                <td colspan="2" class="text-center text-muted">Carregando...</td>
                            </tr>
                        </tbody>
                    </table>
                </div>
            </div>
        </div>
    </div>
</div>

<script src="<?=pihole.fileversion('scripts/js/panic.js')?>"></script>

<? mg.include('scripts/lua/footer.lp', 'r')?>
