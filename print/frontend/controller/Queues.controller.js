sap.ui.define([
  "uim/print/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Print queues: maintain (Manage), pause / resume / deactivate (Operate), show their tasks. */
  return BaseController.extend("uim.print.controller.Queues", {
    onInit: function () {
      this.attachPage("queues", "navQueues", "");
    },

    onQueueStatus: function (event) {
      var status = event.getSource().data("status");
      var row = this.selectedObject("queuesTable");
      if (row) {
        this.invokeAction("SetQueueStatus", { id: row.id, status: status }).then(function (r) {
          this.toast("queueStatusSet", [r.name, this.formatter.enumText.call(this, r.status)]);
        }.bind(this), this.showError.bind(this));
      }
    },

    /** Row press or button: the tasks of the queue. */
    onShowTasks: function (event) {
      var item = event.getParameter("listItem");
      var row = item ? item.getBindingContext().getObject() : this.selectedObject("queuesTable");
      if (row) {
        var view = this.getModel("view");
        view.setProperty("/taskQueue", row.id);
        view.setProperty("/taskStatus", "");
        this.getRouter().navTo("tasks");
      }
    }
  });
});
