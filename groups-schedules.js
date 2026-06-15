/* Pi-hole: Domain Scheduling Extension
 *  Custom javascript for groups-schedules.lp
 */

"use strict";

let schedulesTable;
let ALL_DOMAINS = []; // To hold from API

$(() => {  
  // Load existing domains for the left listbox
  loadAvailableDomains();

  // Load existing schedules into DataTables
  initSchedulesTable();

  // 2. Dual Listbox mechanics
  $("#btn_move_right").on("click", () => {
    let unselected = [];
    $("#available_rules option:selected").each(function() {
      // Move to assigned
      $(this).remove().appendTo("#assigned_rules");
    });
    // Remove selection
    $("#assigned_rules option").prop("selected", false);
  });

  $("#btn_move_left").on("click", () => {
    $("#assigned_rules option:selected").each(function() {
      // Move back to available
      $(this).remove().appendTo("#available_rules");
    });
    // Remove selection
    $("#available_rules option").prop("selected", false);
  });

  // 3. Save Schedule btn
  $("#add_schedule_btn").on("click", saveSchedule);

  // 4. Filters
  $("#filter_available").on("input", function() {
    let term = $(this).val().toLowerCase();
    $("#available_rules option").each(function() {
      let text = $(this).data("fullname").toLowerCase();
      $(this).toggle(text.indexOf(term) > -1);
    });
  });

  $("#filter_assigned").on("input", function() {
    let term = $(this).val().toLowerCase();
    $("#assigned_rules option").each(function() {
      let text = $(this).data("fullname").toLowerCase();
      $(this).toggle(text.indexOf(term) > -1);
    });
  });
});


function loadAvailableDomains() {
  $.ajax({
    url: document.body.dataset.apiurl + "/domains",
    method: "GET",
    dataType: "json",
    success(data) {
      if (data && data.domains) {
        ALL_DOMAINS = data.domains;
        populateAvailableRulesList();
      }
    },
    error(data, exception) {
      console.log("Error fetching domains", data);
      utils.showAlert("error", "", "Failed to load domain rules.");
    }
  });
}

function populateAvailableRulesList() {
  const select = $("#available_rules");
  select.empty();
  
  // Sort domains alphabetically
  ALL_DOMAINS.sort((a, b) => a.domain.localeCompare(b.domain));

  for (const item of ALL_DOMAINS) {
    // Show kind_type, domain name, and comment
    let commentText = item.comment ? " - " + item.comment : "";
    let badge = "[" + item.kind + " " + item.type + "] ";
    let displayStr = badge + item.domain + commentText;
    let option = $("<option></option>")
                    .val(item.id)
                    .text(displayStr)
                    .attr("data-fullname", displayStr);
    select.append(option);
  }
}

function initSchedulesTable() {
  schedulesTable = $("#schedulesTable").DataTable({
    ajax: {
      url: "schedules_backend", // Sem extensão .lp para não sofrer redirect 301
      dataSrc: "schedules",
      type: "GET",
    },
    order: [[0, "asc"]],
    columns: [
      { data: "id", visible: false },
      { data: "name" },
      { data: "days_of_week", render: function(data) {
            if (!data) return "";
            const daysMap = {0:"Dom", 1:"Seg", 2:"Ter", 3:"Qua", 4:"Qui", 5:"Sex", 6:"Sáb"};
            let mapped = data.map(d => daysMap[d]);
            return mapped.join(", ");
        }
      },
      { data: "start_time" },
      { data: "end_time" },
      { data: "domains", render: function(data) { return data ? data.length : 0; } },
      { data: "active", render: function(data, type, row) {
            return data 
                ? '<span class="label label-success">Ativo</span>'
                : '<span class="label label-danger">Inativo</span>';
        }
      },
      { data: null, width: "135px", orderable: false, render: function(data, type, row) {
            let id = row.id;
            let toggleBtn = row.active 
                ? '<button type="button" class="btn btn-warning btn-xs" onclick="toggleSchedule(\''+id+'\')" title="Desativar"><i class="fa fa-ban"></i></button> ' 
                : '<button type="button" class="btn btn-success btn-xs" onclick="toggleSchedule(\''+id+'\')" title="Ativar"><i class="fa fa-check"></i></button> ';

            return '<div class="btn-group">' +
                   toggleBtn +
                   '<button type="button" class="btn btn-primary btn-xs" onclick="editSchedule(\''+id+'\')" title="Editar"><i class="fa fa-pencil-alt"></i></button> ' +
                   '<button type="button" class="btn btn-danger btn-xs" onclick="deleteSchedule(\''+id+'\')" title="Excluir"><i class="fa fa-trash-alt"></i></button>' +
                   '</div>';
        }
      }
    ],
    // Remove default buttons that might not apply
    dom: "<'row'<'col-sm-6'l><'col-sm-6'f>>" +
         "<'row'<'col-sm-12'tr>>" +
         "<'row'<'col-sm-5'i><'col-sm-7'p>>",
    lengthMenu: [[10, 25, 50, -1], [10, 25, 50, "All"]],
  });
}

function saveSchedule() {
  const name = $("#schedule_name").val();
  const start = $("#schedule_start").val();
  const end = $("#schedule_end").val();
  
  // Get days
  let days = [];
  $(".schedule-day:checked").each(function() {
      days.push(parseInt($(this).val()));
  });

  // Get assigned domains
  let selectedDomains = [];
  $("#assigned_rules option").each(function() {
      selectedDomains.push(parseInt($(this).val()));
  });

  if (!name || !start || !end || days.length === 0 || selectedDomains.length === 0) {
      utils.showAlert("warning", "", "Validation Error", "Please fill name, start time, end time, at least 1 day, and at least 1 assigned domain.");
      return;
  }

  const payload = {
      id: $("#edit_schedule_id").val() || utils.hexEncode(Date.now().toString()), // simple UUID generator
      name: name,
      start_time: start,
      end_time: end,
      days_of_week: days,
      domains: selectedDomains,
      active: true // Default enabled
  };

  let currentSchedules = schedulesTable.data().toArray();
  let existingIndex = currentSchedules.findIndex(s => s.id === payload.id);
  
  if (existingIndex > -1) {
      currentSchedules[existingIndex] = payload;
  } else {
      currentSchedules.push(payload);
  }

  let encodedPayload = encodeURIComponent(JSON.stringify({ schedules: currentSchedules }));

  utils.disableAll();
  $.ajax({
      url: "schedules_backend?action=save&payload=" + encodedPayload,
      method: "GET",
      dataType: "json",
      success(data) {
          utils.enableAll();
          if (data.success) {
              utils.showAlert("success", "fas fa-check", "Schedule saved successfully!");
              clearForm();
              schedulesTable.ajax.reload(null, false);
          } else {
              utils.showAlert("error", "fas fa-times", "Failed to save schedule", data.message || JSON.stringify(data));
          }
      },
      error(data, e) {
          utils.enableAll();
          utils.showAlert("error", "", "Server error", data.responseText);
      }
  });
}

function clearForm() {
    $("#schedule_name").val("");
    $("#schedule_start").val("");
    $("#schedule_end").val("");
    $("#edit_schedule_id").val("");
    
    // reset selection dualbox
    populateAvailableRulesList();
    $("#assigned_rules").empty();
    
    $(".schedule-day").prop("checked", false);
    // Checked default Mon-Fri
    $(".schedule-day[value='1'], .schedule-day[value='2'], .schedule-day[value='3'], .schedule-day[value='4'], .schedule-day[value='5']").prop("checked", true);
}

window.deleteSchedule = function(id) {
    if (!confirm("Tem certeza que deseja apagar este agendamento?")) return;
    
    let currentSchedules = schedulesTable.data().toArray();
    currentSchedules = currentSchedules.filter(s => s.id !== id);

    let encodedPayload = encodeURIComponent(JSON.stringify({ schedules: currentSchedules }));

    utils.disableAll();
    $.ajax({
      url: "schedules_backend?action=save&payload=" + encodedPayload,
      method: "GET",
      dataType: "json",
      success(data) {
          utils.enableAll();
          if (data.success) {
              utils.showAlert("success", "fas fa-trash", "Schedule deleted successfully.");
              schedulesTable.ajax.reload(null, false);
          } else {
              utils.showAlert("error", "fas fa-times", "Failed to delete schedule", data.message);
          }
      },
      error(data, e) {
          utils.enableAll();
          utils.showAlert("error", "", "Server error", data.responseText);
      }
  });
};

window.editSchedule = function(id) {
    // Find from loaded data in DataTable
    let data = schedulesTable.data().toArray();
    let sch = data.find(d => d.id === id);
    if (!sch) return;

    $("#schedule_name").val(sch.name);
    $("#schedule_start").val(sch.start_time);
    $("#schedule_end").val(sch.end_time);
    $("#edit_schedule_id").val(sch.id);
    
    // Set days
    $(".schedule-day").prop("checked", false);
    if (sch.days_of_week) {
        sch.days_of_week.forEach(d => {
           $(".schedule-day[value='"+d+"']").prop("checked", true); 
        });
    }

    // Move domains to right
    populateAvailableRulesList();
    $("#assigned_rules").empty();
    
    if (sch.domains && sch.domains.length > 0) {
        sch.domains.forEach(domainId => {
            // Find option in left
            let opt = $("#available_rules option[value='"+domainId+"']");
            if (opt.length > 0) {
                opt.remove().appendTo("#assigned_rules");
            }
        });
    }

    // Scroll top
    $("html, body").animate({ scrollTop: 0 }, "fast");
};

window.toggleSchedule = function(id) {
    let currentSchedules = schedulesTable.data().toArray();
    let sch = currentSchedules.find(s => s.id === id);
    if (!sch) return;

    // Invert the active status
    sch.active = !sch.active;

    let encodedPayload = encodeURIComponent(JSON.stringify({ schedules: currentSchedules }));

    utils.disableAll();
    $.ajax({
      url: "schedules_backend?action=save&payload=" + encodedPayload,
      method: "GET",
      dataType: "json",
      success(data) {
          utils.enableAll();
          if (data.success) {
              utils.showAlert("success", "fas fa-sync", "Status do agendamento atualizado com sucesso!");
              schedulesTable.ajax.reload(null, false);
          } else {
              utils.showAlert("error", "fas fa-times", "Erro ao atualizar status", data.message);
          }
      },
      error(data, e) {
          utils.enableAll();
          utils.showAlert("error", "", "Erro no servidor", data.responseText);
      }
  });
};
