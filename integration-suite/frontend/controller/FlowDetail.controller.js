sap.ui.define([
  "uim/integrationsuite/controller/BaseController",
  "uim/integrationsuite/model/models"
], function (BaseController, models) {
  "use strict";

  /**
   * One integration flow: sender and receiver (adapter, endpoint), mapping
   * and steps, the runtime (deployed version, error, undeployed changes)
   * and its latest messages. Deploy, undeploy and send a test message
   * (Operate); edit and delete (Develop).
   */
  return BaseController.extend("uim.integrationsuite.controller.FlowDetail", {
    onInit: function () {
      this.attachPage("flow", "flowTitle", "", function (tab, args) {
        this._id = args.id;
        this.getView().bindElement({
          path: models.entityPath("IntegrationFlows", args.id),
          parameters: { $select: "id,packageId,stepsText,description,updatedAt,updatedBy,senderEndpoint,receiverEndpoint,timeoutSeconds" },
          events: {
            dataReceived: function (event) {
              if (event.getParameter("error")) {
                this.showError(event.getParameter("error"));
              }
              this.updateHeader();
            }.bind(this)
          }
        });
        this.applyFilters("flowMessagesTable", this.eqFilters({ flowId: args.id }));
        this.updateHeader();
      }, "design");
    },

    updateHeader: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      context.requestObject().then(function (f) {
        if (f) {
          this.getModel("view").setProperty("/pageTitle", f.name);
        }
      }.bind(this)).catch(function () { /* shown by dataReceived */ });
    },

    current: function () {
      var context = this.getView().getBindingContext();
      return context ? context.getObject() : null;
    },

    /** The REST endpoint applications send messages to. */
    endpointUrl: function (id) {
      return id ? window.location.origin + this.apiRoot() + "/flows/" + encodeURIComponent(id) + "/messages" : "";
    },

    onRefreshDetail: function () {
      var context = this.getView().getBindingContext();
      if (context) {
        context.refresh();
      }
      this.byId("flowMessagesTable").getBinding("items").refresh();
    },

    onOpenPackage: function () {
      var f = this.current();
      this.showFlows({ flwPackage: f ? f.packageId : "" }, true);
    },

    onDeploy: function () {
      var f = this.current();
      if (f) {
        this.deployFlow(f).then(this.onRefreshDetail.bind(this));
      }
    },

    onUndeploy: function () {
      var f = this.current();
      if (f) {
        this.undeployFlow(f).then(this.onRefreshDetail.bind(this));
      }
    },

    onSend: function () {
      var f = this.current();
      if (f) {
        this.openSend(f);
      }
    },

    /** After a test message: the counters and messages of this flow. */
    showSent: function (m) {
      BaseController.prototype.showSent.call(this, m);
      this.onRefreshDetail();
    },

    onEditFlow: function () {
      var context = this.getView().getBindingContext();
      if (context) {
        this.editEntity("flow", context.getPath());
      }
    },

    onDeleteFlow: function () {
      var context = this.getView().getBindingContext();
      var f = this.current();
      if (!context || !f) {
        return;
      }
      this.confirm("confirmDelete", [f.name]).then(function () {
        return context.delete().then(function () {
          this.toast("deleted");
          this.getRouter().navTo("design", { tab: "flows" }, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onRetry: function () {
      var row = this.selectedObject("flowMessagesTable");
      if (row) {
        this.retryMessage(row).then(this.onRefreshDetail.bind(this));
      }
    },

    onOpenMonitor: function () {
      this.showMessages({ msgFlow: this._id });
    }
  });
});
