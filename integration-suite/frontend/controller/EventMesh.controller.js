sap.ui.define([
  "uim/integrationsuite/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Event mesh: queues (capacity, retention, dead message queue) and topic
   * subscriptions that route published events into them ("*" matches one
   * level of the topic, ">" the rest). Publish events and purge queues
   * (Operate); maintain queues and subscriptions (Develop).
   */
  return BaseController.extend("uim.integrationsuite.controller.EventMesh", {
    onInit: function () {
      this.attachPage("eventmesh", "navEventMesh", "queues", function () {
        this.resumeTables(["queuesTable"]);
        this.onSubscriptionFilter();
      });
    },

    /** The create dialog of a subscription is prefilled with the queue of the filter. */
    dialogPrefill: function (key) {
      var queue = this.getModel("view").getProperty("/subQueue");
      return key === "subscription" && queue ? { queueId: queue } : {};
    },

    onSubscriptionFilter: function () {
      this.applyFilters("subscriptionsTable", this.eqFilters({ queueId: this.getModel("view").getProperty("/subQueue") }));
    },

    onClearSubscriptionFilter: function () {
      this.resetFilters({ subQueue: "" }, this.onSubscriptionFilter);
    },

    /** A queue row shows its subscriptions. */
    onQueueSubscriptions: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getModel("view").setProperty("/subQueue", row.id);
      this.getRouter().navTo("eventmesh", { tab: "subscriptions" });
    },

    onPurgeQueue: function () {
      var row = this.selectedObject("queuesTable");
      if (!row) {
        return;
      }
      this.confirm("confirmPurgeQueue", [row.name]).then(function () {
        this.invokeAction("PurgeQueue", { id: row.id }).then(function () {
          this.toast("queuePurged", [row.name]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onClosePublished: function () {
      this.getModel("view").setProperty("/published", null);
    }
  });
});
