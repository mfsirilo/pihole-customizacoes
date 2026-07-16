/* Pi-hole: A black hole for Internet advertisements
 *  (c) 2017 Pi-hole, LLC (https://pi-hole.net)
 *  Network-wide ad blocking via your own hardware.
 *
 *  This file is copyright under the latest version of the EUPL.
 *  Please see LICENSE file for your rights under this license.  */

$(document).ready(function() {
    var actionInFlight = false;

    // Refresh button
    $("#btnRefreshVPN").on("click", function() {
        location.reload();
    });

    // Add User logic
    $("#newClientName").on("keypress", function(e) {
        if (e.which == 13) { // Enter key
            $("#btnConfirmAddUser").click();
        }
    });

    $("#btnConfirmAddUser").on("click", function() {
        var clientName = $("#newClientName").val().trim();
        if (!clientName) {
            alert("Please enter a client name.");
            return;
        }
        
        // Basic validation (alphanumeric, dashes, underscores)
        if (!/^[a-zA-Z0-9_-]+$/.test(clientName)) {
            alert("Invalid name. Please use only letters, numbers, dashes, or underscores.");
            return;
        }

        var $btn = $(this);
        $btn.prop("disabled", true).html('<i class="fa fa-spinner fa-spin"></i> Creating...');
        
        actionInFlight = true;
        $.ajax({
            url: "vpn.lp",
            type: "GET",
            data: { action: "add", user: clientName },
            dataType: "json",
            success: function(response) {
                if (response.status === "success") {
                    $("#addUserModal").modal("hide");
                    showAlert("alert-success", response.message);
                    setTimeout(function() { location.reload(); }, 1000);
                } else {
                    actionInFlight = false;
                    alert(response.message);
                    $btn.prop("disabled", false).html('Create Client');
                }
            },
            error: function(xhr, status, error) {
                actionInFlight = false;
                alert("Request failed: " + error);
                $btn.prop("disabled", false).html('Create Client');
            }
        });
    });

    // Action buttons (qr, config, disable, enable, remove)
    $(".vpn-action-btn").on("click", function(e) {
        e.preventDefault();
        
        var $btn = $(this);
        var action = $btn.data("action");
        var user = $btn.data("user");

        if (action === "remove") {
            if (!confirm("Are you sure you want to completely remove VPN user '" + user + "'? This action cannot be undone.")) {
                return;
            }
        } else if (action === "qr" || action === "config") {
            // For QR/Config simply open the modals when data returns
            fetchDataAndOpenModal($btn, action, user);
            return;
        }

        // Disable button to prevent double clicks; pause online polling during action
        actionInFlight = true;
        var originalHtml = $btn.html();
        $btn.prop("disabled", true).html('<i class="fa fa-spinner fa-spin"></i> Processing...');

        $.ajax({
            url: "vpn.lp",
            type: "GET",
            data: {
                action: action,
                user: user
            },
            dataType: "json",
            success: function(response) {
                if (response.status === "success") {
                    showAlert("alert-success", response.message);
                    // Reload table after a short delay
                    setTimeout(function() {
                        location.reload();
                    }, 1000);
                } else {
                    actionInFlight = false;
                    showAlert("alert-danger", response.message);
                    $btn.prop("disabled", false).html("Retry Action");
                }
            },
            error: function(xhr, status, error) {
                actionInFlight = false;
                showAlert("alert-danger", "Request failed: " + error);
                $btn.prop("disabled", false).html("Retry");
            }
        });
    });

    // Fetches QR code or Config content and displays it in the respective modal
    function fetchDataAndOpenModal($btn, action, user) {
        var originalHtml = $btn.html();
        $btn.prop("disabled", true).html('<i class="fa fa-spinner fa-spin"></i>');
        
        $.ajax({
            url: "vpn.lp",
            type: "GET",
            data: { action: action, user: user },
            dataType: "json",
            success: function(response) {
                $btn.prop("disabled", false).html(originalHtml);
                if (response.status === "success") {
                    if (action === "qr") {
                        $("#qrUserName").text(user);
                        $("#qrContent").html(response.qr_svg);
                        $("#qrModal").modal("show");
                    } else if (action === "config") {
                        $("#configUserName").text(user);
                        $("#configContent").text(response.config);
                        
                        // Setup dynamic Download button
                        $("#btnDownloadConfig").off("click").on("click", function() {
                            var blob = new Blob([response.config], { type: "text/plain" });
                            var link = document.createElement("a");
                            link.href = window.URL.createObjectURL(blob);
                            link.download = user + ".conf";
                            document.body.appendChild(link);
                            link.click();
                            document.body.removeChild(link);
                        });
                        
                        $("#configModal").modal("show");
                    }
                } else {
                    showAlert("alert-danger", response.message);
                }
            },
            error: function(xhr, status, error) {
                $btn.prop("disabled", false).html(originalHtml);
                showAlert("alert-danger", "Request failed: " + error);
            }
        });
    }
    
    function showAlert(typeClass, message) {
        var $alert = $("#vpnAlert");
        $alert.removeClass("alert-success alert-danger").addClass(typeClass);
        $alert.html(message).slideDown();

        setTimeout(function() {
            $alert.slideUp();
        }, 5000);
    }

    // --- Column sorting ---
    var sortCol = parseInt(localStorage.getItem('vpn_sortCol'));
    if (isNaN(sortCol)) sortCol = 4; // padrão: Online Now
    var sortDir = parseInt(localStorage.getItem('vpn_sortDir'));
    if (isNaN(sortDir)) sortDir = 1;

    function compareIp(a, b) {
        var ap = a.split('.').map(Number);
        var bp = b.split('.').map(Number);
        for (var i = 0; i < 4; i++) {
            var d = (ap[i] || 0) - (bp[i] || 0);
            if (d !== 0) return d;
        }
        return 0;
    }

    function getCellValue($row, col) {
        var $td = $row.find('td').eq(col);
        if (col === 4) { // Online Now: online first (0), offline last (1)
            return $td.find('.label-success').length > 0 ? '0' : '1';
        }
        return $td.text().trim().toLowerCase();
    }

    function sortTable(col, dir) {
        var $tbody = $('#vpnClientsTable tbody');
        var rows = $tbody.find('tr').toArray();

        rows.sort(function(a, b) {
            var va = getCellValue($(a), col);
            var vb = getCellValue($(b), col);
            var cmp;
            if (col === 1 || col === 2) { // IP columns
                cmp = compareIp(va, vb);
            } else {
                cmp = va < vb ? -1 : va > vb ? 1 : 0;
            }
            return dir * cmp;
        });

        $.each(rows, function(_, row) { $tbody.append(row); });

        // Update sort indicators on headers
        $('#vpnClientsTable thead th[data-sortable]').each(function() {
            var idx = $(this).index();
            $(this).find('.sort-icon').remove();
            if (idx === col) {
                var icon = dir === 1 ? 'fa-sort-asc' : 'fa-sort-desc';
                $(this).append(' <span class="sort-icon"><i class="fa ' + icon + '"></i></span>');
            } else {
                $(this).append(' <span class="sort-icon" style="opacity:0.3"><i class="fa fa-sort"></i></span>');
            }
        });
    }

    $('#vpnClientsTable thead th[data-sortable]').on('click', function() {
        var col = $(this).index();
        sortDir = (col === sortCol) ? -sortDir : 1;
        sortCol = col;
        localStorage.setItem('vpn_sortCol', sortCol);
        localStorage.setItem('vpn_sortDir', sortDir);
        sortTable(sortCol, sortDir);
    });

    sortTable(sortCol, sortDir);

    // --- Live online status polling ---
    var firstPoll = true;

    function formatAgo(seconds) {
        if (seconds < 60) return seconds + "s atrás";
        if (seconds < 3600) return Math.floor(seconds / 60) + "m atrás";
        return Math.floor(seconds / 3600) + "h atrás";
    }

    function pollOnlineStatus() {
        if (actionInFlight) return;
        $.ajax({
            url: "vpn.lp",
            type: "GET",
            data: { action: "wgstatus" },
            dataType: "json",
            timeout: 8000,
            success: function(data) {
                $(".wg-online-status").each(function() {
                    var ip = $(this).data("virtualip");
                    if (!ip || data[ip] === undefined) return;
                    var p = data[ip];
                    if (p.online) {
                        $(this).html('<span class="label label-success"><i class="fa fa-circle"></i> Online</span>');
                    } else {
                        var txt = p.ago > 0 ? formatAgo(p.ago) : "Nunca";
                        $(this).html('<span class="label label-default" title="' + txt + '"><i class="fa fa-circle-o"></i> Offline</span>');
                    }
                });
                if (firstPoll) {
                    firstPoll = false;
                    if (sortCol === 4) sortTable(sortCol, sortDir);
                }
            }
        });
    }

    pollOnlineStatus();
    setInterval(pollOnlineStatus, 10000);
});
