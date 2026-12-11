sap.ui.define([
  "uim/automationpilot/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Automation without anyone pressing a button: schedules (once or by a
   * cron expression, run by the housekeeping worker) and event triggers
   * (a published event whose type, source and condition match starts the
   * command; the event data are mapped to inputs). Maintained with Design;
   * pausing, resuming and publishing events need Execute.
   */
  return BaseController.extend("uim.automationpilot.controller.Schedules", {
    onInit: function () {
      this.attachPage("schedules", "navSchedules", "schedules", function () {
        this.resumeTables(["triggersTable"]);
        this.onScheduleFilter();
      });
    },

    onScheduleFilter: function () {
      this.applyFilters("schedulesTable", this.eqFilters({ status: this.getModel("view").getProperty("/schStatus") }));
    },

    /** Pause or resume the selected schedule (resuming computes the next run). */
    onScheduleAction: function (event) {
      var action = event.getSource().data("action");
      var row = this.selectedObject("schedulesTable");
      if (row) {
        this.invokeAction(action, { id: row.id }).then(function (s) {
          this.toast("statusChanged", [s.name, this.formatter.enumText.call(this, s.status)]);
        }.bind(this), this.showError.bind(this));
      }
    },

    onTriggerActive: function (event) {
      var active = event.getSource().data("active") === "true";
      var row = this.selectedObject("triggersTable");
      if (!row) {
        return;
      }
      this.setBusy(true);
      this.patchEntity("Triggers", row.id, { active: active }).then(function () {
        this.toast("statusChanged", [row.name, this.text(active ? "enum_active" : "enum_paused")]);
        this.refreshAll();
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    /** A row opens the execution it started last. */
    onOpenLastExecution: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      if (row.lastExecutionId) {
        this.getRouter().navTo("execution", { id: row.lastExecutionId });
      }
    },

    onOpenCommand: function (event) {
      var row = event.getSource().getBindingContext().getObject();
      this.getRouter().navTo("command", { id: row.commandId });
    }
  });
});
