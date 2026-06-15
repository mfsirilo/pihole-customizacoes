/* Pi-hole: A black hole for Internet advertisements
 *  (c) 2017 Pi-hole, LLC (https://pi-hole.net)
 *  Network-wide ad blocking via your own hardware.
 *
 *  This file is copyright under the latest version of the EUPL.
 *  Please see LICENSE file for your rights under this license.  */

$(document).ready(function() {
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
                    alert(response.message);
                    $btn.prop("disabled", false).html('Create Client');
                }
            },
            error: function(xhr, status, error) {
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
        
        // Disable button to prevent double clicks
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
                    showAlert("alert-danger", response.message);
                    $btn.prop("disabled", false).html("Retry Action");
                }
            },
            error: function(xhr, status, error) {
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
});
