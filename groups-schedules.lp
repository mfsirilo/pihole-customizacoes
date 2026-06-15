<? --[[
*  Pi-hole: A black hole for Internet advertisements
*  (c) 2017 Pi-hole, LLC (https://pi-hole.net)
*  Network-wide ad blocking via your own hardware.
*
*  This file is copyright under the latest version of the EUPL.
*  Please see LICENSE file for your rights under this license.
--]]

mg.include('scripts/lua/header_authenticated.lp','r')
?>

<!-- Title -->
<div class="page-header">
    <h1>Domain Schedules (Agendamentos)</h1>
</div>

<!-- Schedule Input Form / Modal -->
<div class="row">
    <div class="col-md-12">
        <div class="box" id="add-schedule">
            <div class="box-header with-border">
                <h3 class="box-title">
                    Add a new Schedule
                </h3>
            </div>
            <!-- /.box-header -->
            <div class="box-body">
                <form id="schedule-form" autocomplete="off">
                    <div class="row">
                        <div class="col-md-4 form-group">
                            <label for="schedule_name">Schedule Name / Description:</label>
                            <input id="schedule_name" type="text" class="form-control" placeholder="e.g. Bedtime for Kids" required>
                        </div>
                        <div class="col-md-4 form-group">
                            <label for="schedule_start">Start Time (Ativar Regra):</label>
                            <input id="schedule_start" type="time" class="form-control" required>
                            <small>Ex: 22:00 (A regra ficará ATIVA para bloquear/filtrar)</small>
                        </div>
                        <div class="col-md-4 form-group">
                            <label for="schedule_end">End Time (Desativar Regra):</label>
                            <input id="schedule_end" type="time" class="form-control" required>
                            <small>Ex: 07:00 (A regra ficará INATIVA liberando geral)</small>
                        </div>
                    </div>
                    
                    <div class="row">
                        <div class="col-md-12 form-group">
                            <label>Days of the Week:</label><br>
                            <span style="display: inline-block; margin-right: 15px;">
                                <input type="checkbox" class="schedule-day" id="day_0" value="0">
                                <label for="day_0">Dom</label>
                            </span>
                            <span style="display: inline-block; margin-right: 15px;">
                                <input type="checkbox" class="schedule-day" id="day_1" value="1" checked>
                                <label for="day_1">Seg</label>
                            </span>
                            <span style="display: inline-block; margin-right: 15px;">
                                <input type="checkbox" class="schedule-day" id="day_2" value="2" checked>
                                <label for="day_2">Ter</label>
                            </span>
                            <span style="display: inline-block; margin-right: 15px;">
                                <input type="checkbox" class="schedule-day" id="day_3" value="3" checked>
                                <label for="day_3">Qua</label>
                            </span>
                            <span style="display: inline-block; margin-right: 15px;">
                                <input type="checkbox" class="schedule-day" id="day_4" value="4" checked>
                                <label for="day_4">Qui</label>
                            </span>
                            <span style="display: inline-block; margin-right: 15px;">
                                <input type="checkbox" class="schedule-day" id="day_5" value="5" checked>
                                <label for="day_5">Sex</label>
                            </span>
                            <span style="display: inline-block; margin-right: 15px;">
                                <input type="checkbox" class="schedule-day" id="day_6" value="6">
                                <label for="day_6">Sáb</label>
                            </span>
                        </div>
                    </div>

                    <div class="row" style="margin-top:20px;">
                        <div class="col-md-12">
                            <label>Assigned Domains / Rules (Dual Listbox)</label>
                        </div>
                        <div class="col-xs-5">
                            <b>Available Rules (Pi-Hole Domains)</b>
                            <input type="text" id="filter_available" class="form-control" placeholder="Filtrar por nome ou comentário..." style="margin-bottom: 5px;">
                            <select id="available_rules" class="form-control" size="10" multiple="multiple"></select>
                        </div>
                        <div class="col-xs-2 text-center" style="padding-top:70px;">
                            <button type="button" id="btn_move_right" class="btn btn-default btn-block"><i class="fa fa-angle-right"></i></button>
                            <button type="button" id="btn_move_left" class="btn btn-default btn-block"><i class="fa fa-angle-left"></i></button>
                        </div>
                        <div class="col-xs-5">
                            <b>Assigned Rules for this Schedule</b>
                            <input type="text" id="filter_assigned" class="form-control" placeholder="Filtrar..." style="margin-bottom: 5px;">
                            <select id="assigned_rules" name="assigned_rules[]" class="form-control" size="10" multiple="multiple" required></select>
                        </div>
                    </div>
                    
                    <div class="row" style="margin-top: 20px;">
                        <div class="col-md-12">
                            <button type="button" class="btn btn-primary pull-right" id="add_schedule_btn">Save Schedule</button>
                            <input type="hidden" id="edit_schedule_id" value="">
                        </div>
                    </div>
                </form>
            </div>
            <!-- /.box-body -->
        </div>
        <!-- /.box -->
    </div>
</div>

<!-- Schedules List -->
<div class="row">
    <div class="col-md-12">
        <div class="box" id="schedules-list">
            <div class="box-header with-border">
                <h3 class="box-title">
                    List of Schedules
                </h3>
            </div>
            <!-- /.box-header -->
            <div class="box-body">
                <table id="schedulesTable" class="table table-striped table-bordered" width="100%">
                    <thead>
                        <tr>
                            <th>ID</th>
                            <th>Name</th>
                            <th>Days</th>
                            <th>Start</th>
                            <th>End</th>
                            <th>Domains Count</th>
                            <th>Status (Ativo/Inativo)</th>
                            <th>Action</th>
                        </tr>
                    </thead>
                    <tbody>
                        <!-- Preenchido via AJAX -->
                    </tbody>
                </table>
            </div>
            <!-- /.box-body -->
        </div>
        <!-- /.box -->
    </div>
</div>

<script src="<?=pihole.fileversion('vendor/bootstrap-select/bootstrap-select.min.js')?>"></script>
<script src="<?=pihole.fileversion('vendor/bootstrap-toggle/bootstrap-toggle.min.js')?>"></script>
<script src="<?=pihole.fileversion('scripts/js/groups-schedules.js')?>"></script>

<? mg.include('scripts/lua/footer.lp','r')?>
