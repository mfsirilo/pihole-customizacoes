/* Pi-hole: A black hole for Internet advertisements
 *  (c) 2017 Pi-hole, LLC (https://pi-hole.net)
 *  Network-wide ad blocking via your own hardware.
 *
 *  This file is copyright under the latest version of the EUPL.
 *  Please see LICENSE file for your rights under this license.  */

$(document).ready(function() {
    var currentActive = false;
    var actionInFlight = false;

    function escapeHtml(str) {
        return String(str)
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
            .replace(/"/g, "&quot;")
            .replace(/'/g, "&#39;");
    }

    function showAlert(typeClass, message) {
        var $alert = $("#panicAlert");
        $alert.stop(true, true).removeClass("alert-success alert-danger alert-warning alert-info").addClass(typeClass);
        $alert.html(escapeHtml(message)).slideDown();
        setTimeout(function() {
            $alert.slideUp();
        }, 6000);
    }

    function renderState(data) {
        currentActive = Boolean(data.active);

        $("#panicGroupCount").text(data.group_count !== undefined ? data.group_count : "-");
        $("#panicSuspendedCount").text(data.suspended_count !== undefined ? data.suspended_count : 0);
        $("#panicActivatedAt").text(data.activated_at ? data.activated_at : "-");

        $("#presetGoogle").prop("checked", Boolean(data.allow_google));
        $("#presetInternal").prop("checked", Boolean(data.allow_internal));

        var $banner = $("#panicBanner");
        var $btn = $("#btnTogglePanic");
        var $badge = $("#panic-sidebar-badge");

        if (currentActive) {
            $banner.removeClass("callout-success").addClass("callout-danger");
            $("#panicBannerTitle").html('<i class="fa fa-exclamation-triangle"></i> MODO PÂNICO ATIVO');
            $("#panicBannerDesc").text(
                "Bloqueio total (.*) em vigor em todos os grupos. Somente os presets habilitados e os domínios da Whitelist do Modo Pânico estão liberados."
            );
            $btn.removeClass("btn-danger").addClass("btn-success")
                .html('<i class="fa fa-power-off"></i> DESATIVAR MODO PÂNICO');
            $badge.show();
        } else {
            $banner.removeClass("callout-danger").addClass("callout-success");
            $("#panicBannerTitle").html('<i class="fa fa-shield-alt"></i> Modo Pânico DESATIVADO');
            $("#panicBannerDesc").text("A filtragem normal do Pi-hole está em execução em todos os grupos.");
            $btn.removeClass("btn-success").addClass("btn-danger")
                .html('<i class="fa fa-exclamation-triangle"></i> ATIVAR MODO PÂNICO');
            $badge.hide();
        }
        $btn.prop("disabled", false);

        var $tbody = $("#panicWhitelistTable tbody");
        $tbody.empty();
        var list = Array.isArray(data.whitelist) ? data.whitelist : [];
        if (list.length === 0) {
            $tbody.append(
                '<tr><td colspan="2" class="text-center text-muted">Nenhum domínio extra cadastrado na whitelist do Modo Pânico.</td></tr>'
            );
        } else {
            list.forEach(function(item) {
                var isRegex = item.indexOf("regex:") === 0;
                var badge = isRegex
                    ? ' <span class="label label-info">Regex</span>'
                    : ' <span class="label label-default">Domínio</span>';
                var row =
                    "<tr>" +
                    "<td><code>" + escapeHtml(item) + "</code>" + badge + "</td>" +
                    "<td>" +
                    '<button type="button" class="btn btn-xs btn-danger btn-remove-panic-domain" data-domain="' + escapeHtml(item) + '">' +
                    '<i class="fa fa-trash"></i> Remover</button>' +
                    "</td>" +
                    "</tr>";
                $tbody.append(row);
            });
        }
    }

    function callPanic(params, onDone) {
        if (actionInFlight) {
            return;
        }
        actionInFlight = true;
        $("#btnTogglePanic, #btnSavePresets, #btnAddPanicDomain, #btnRefreshPanic, .btn-remove-panic-domain").prop("disabled", true);

        $.ajax({
            url: "panic",
            type: "GET",
            data: params,
            dataType: "json",
            success: function(response) {
                actionInFlight = false;
                $("#btnSavePresets, #btnAddPanicDomain, #btnRefreshPanic, .btn-remove-panic-domain").prop("disabled", false);
                if (response && response.status === "ok") {
                    renderState(response);
                    if (response.message) {
                        showAlert("alert-success", response.message);
                    }
                    if (typeof onDone === "function") {
                        onDone(true, response);
                    }
                } else {
                    $("#btnTogglePanic").prop("disabled", false);
                    var msg = (response && response.message) ? response.message : "Erro ao processar solicitação.";
                    showAlert("alert-danger", msg);
                    if (typeof onDone === "function") {
                        onDone(false, response);
                    }
                }
            },
            error: function(xhr, status, error) {
                actionInFlight = false;
                $("#btnTogglePanic, #btnSavePresets, #btnAddPanicDomain, #btnRefreshPanic, .btn-remove-panic-domain").prop("disabled", false);
                showAlert("alert-danger", "Falha na comunicação com o servidor: " + error);
                if (typeof onDone === "function") {
                    onDone(false, null);
                }
            }
        });
    }

    $("#btnRefreshPanic").on("click", function() {
        callPanic({ action: "status" });
    });

    $("#btnTogglePanic").on("click", function() {
        if (currentActive) {
            if (!confirm("Desativar o Modo Pânico e restaurar o tráfego e a whitelist originais?")) {
                return;
            }
            $("#btnTogglePanic").html('<i class="fa fa-spinner fa-spin"></i> Desativando...');
            callPanic({ action: "disable" });
        } else {
            if (!confirm("ATENÇÃO: Ativar o Modo Pânico bloqueará TODO o tráfego DNS em TODOS os grupos, liberando apenas os presets e a whitelist do Modo Pânico. Continuar?")) {
                return;
            }
            $("#btnTogglePanic").html('<i class="fa fa-spinner fa-spin"></i> Ativando...');
            callPanic({ action: "enable" });
        }
    });

    $("#btnSavePresets").on("click", function() {
        var g = $("#presetGoogle").is(":checked") ? "1" : "0";
        var i = $("#presetInternal").is(":checked") ? "1" : "0";
        callPanic({ action: "presets", google: g, internal: i });
    });

    $("#panicWhitelistForm").on("submit", function(e) {
        e.preventDefault();
        var domain = $("#panicDomainInput").val().trim();
        if (!domain) {
            showAlert("alert-warning", "Informe um domínio ou expressão regular para adicionar.");
            return;
        }
        callPanic({ action: "add", domain: domain }, function(ok) {
            if (ok) {
                $("#panicDomainInput").val("");
            }
        });
    });

    $("#panicWhitelistTable").on("click", ".btn-remove-panic-domain", function() {
        var domain = $(this).data("domain");
        if (!domain) {
            return;
        }
        if (!confirm("Remover '" + domain + "' da whitelist do Modo Pânico?")) {
            return;
        }
        callPanic({ action: "remove", domain: domain });
    });

    // Initial load
    callPanic({ action: "status" });
});
