sap.ui.define([
  "uim/eventmesh/controller/BaseController",
  "uim/eventmesh/model/models",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator"
], function (BaseController, models, Filter, FilterOperator) {
  "use strict";

  /**
   * One queue: its fill level, messages and subscriptions. Receive takes
   * the next message (urgent ones first) and shows it, to be acknowledged
   * or returned; Publish sends one directly to the queue; Purge removes the
   * open messages.
   */
  return BaseController.extend("uim.eventmesh.controller.QueueDetail", {
    onInit: function () {
      this.attachPage("queue", "queue", "messages", function (tab, args) {
        this._id = args.id;
        this.getView().bindElement({
          path: models.entityPath("Queues", args.id),
          parameters: { $select: "brokerServiceId,createdAt,createdBy,updatedAt,updatedBy" },
          events: {
            dataReceived: function (event) {
              if (event.getParameter("error")) {
                this.showError(event.getParameter("error"));
              }
            }.bind(this)
          }
        });
        var filters = [new Filter("queueId", FilterOperator.EQ, args.id)];
        this.applyFilters("messagesTable", filters);
        this.applyFilters("subscriptionsTable", filters);
      }, "queues");
    },

    /** Tabs keep the queue in the address. */
    onDetailTab: function (event) {
      this.getRouter().navTo("queue", { id: this._id, tab: event.getParameter("key") }, true);
    },

    onReceive: function () {
      this.receiveFrom({ queueId: this._id });
    },

    onPublishHere: function () {
      var context = this.getView().getBindingContext();
      this.openDialog("publish", { destination: "queue", queueId: this._id,
        brokerServiceId: context ? context.getProperty("brokerServiceId") : "" });
    },

    onPurge: function () {
      var name = this.getView().getBindingContext().getProperty("name");
      this.confirm("confirmPurgeQueue", [name]).then(function () {
        this.invokeAction("PurgeQueue", { id: this._id }).then(function (r) {
          this.toast("queuePurged", [r.messages]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onEditQueue: function () {
      this.editEntity("queue", models.entityPath("Queues", this._id));
    },

    onDeleteQueue: function () {
      var context = this.getView().getBindingContext();
      this.confirm("confirmDeleteQueue", [context.getProperty("name")]).then(function () {
        context.delete().then(function () {
          this.toast("deleted");
          this.getRouter().navTo("queues", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onOpenMessage: function (event) {
      this.openDetails("EventMessages", event.getParameter("listItem").getBindingContext().getProperty("id"));
    },

    onOpenSubscription: function (event) {
      this.openDetails("Subscriptions", event.getParameter("listItem").getBindingContext().getProperty("id"));
    }
  });
});
