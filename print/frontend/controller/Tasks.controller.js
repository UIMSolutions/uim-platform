sap.ui.define([
  "uim/print/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Print monitor: the print tasks of all queues, filtered by status and
   * queue; print a file in one step, submit a task for a stored document,
   * cancel, retry and (Operate) set the status of tasks.
   */
  return BaseController.extend("uim.print.controller.Tasks", {
    onInit: function () {
      this.attachPage("tasks", "navTasks", "", function () {
        this.onFilter();
      });
    },

    /** Status and queue filter (the status may come from an overview tile). */
    onFilter: function () {
      var view = this.getModel("view");
      var combo = this.byId("queueFilter");
      if (combo && !combo.getValue()) {
        view.setProperty("/taskQueue", ""); // cleared
      }
      this.applyFilters("tasksTable", this.eqFilters({
        status: view.getProperty("/taskStatus"),
        queueId: view.getProperty("/taskQueue")
      }));
    },

    /** "Retries: 1" */
    retriesText: function (label, count) {
      return label + ": " + count;
    },

    /** New task / print job: preselect the queue of the filter. */
    dialogPrefill: function (key) {
      var queue = this.getModel("view").getProperty("/taskQueue");
      return queue && (key === "task" || key === "print") ? { queueId: queue } : {};
    },

    onCancelTask: function () {
      var row = this.selectedObject("tasksTable");
      if (row) {
        this.confirm("confirmCancel", [row.jobName]).then(function () {
          this.invokeAction("CancelTask", { id: row.id }).then(function () {
            this.toast("taskCancelled", [row.jobName]);
          }.bind(this), this.showError.bind(this));
        }.bind(this));
      }
    },

    onRetryTask: function () {
      var row = this.selectedObject("tasksTable");
      if (row) {
        this.invokeAction("RetryTask", { id: row.id }).then(function () {
          this.toast("taskRetried", [row.jobName]);
        }.bind(this), this.showError.bind(this));
      }
    },

    onSetTaskStatus: function (event) {
      var row = this.selectedObject("tasksTable");
      var status = event.getParameter("item").getKey();
      if (row) {
        this.invokeAction("SetTaskStatus", { id: row.id, status: status }).then(function (r) {
          this.toast("statusSet", [r.jobName, this.formatter.enumText.call(this, r.status)]);
        }.bind(this), this.showError.bind(this));
      }
    }
  });
});
