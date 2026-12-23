sap.ui.define([
  "uim/privatelink/controller/BaseController",
  "sap/m/MessageBox",
  "uim/privatelink/model/models"
], function (BaseController, MessageBox, models) {
  "use strict";

  /**
   * One service instance: its details, its private endpoints (the approval
   * workflow) and the bindings of applications. The state of the instance
   * follows its endpoints; suspending it stops new bindings.
   */
  return BaseController.extend("uim.privatelink.controller.InstanceDetail", {
    onInit: function () {
      this.attachPage("instance", "instanceTitle", "info", function (tab, args) {
        this._id = args.id;
        var path = models.entityPath("ServiceInstances", args.id);
        this.getView().bindElement({ path: path, events: {
          dataReceived: function (event) {
            if (event.getParameter("error")) {
              this.getRouter().navTo("instances", {}, true);
            }
          }.bind(this)
        } });
        this.getModel("view").setProperty("/instance/id", args.id);
        var filters = this.eqFilters({ serviceInstanceId: args.id });
        this.applyFilters("instanceEndpoints", filters);
        this.applyFilters("instanceBindings", filters);
      }, "instances");
    },

    /** The instance of the page as plain object (null before it is loaded). */
    instance: function () {
      var context = this.getView().getBindingContext();
      return context ? context.getObject() : null;
    },

    onEditInstance: function () {
      this.editEntity("instance", models.entityPath("ServiceInstances", this._id));
    },

    onSuspend: function () {
      var i = this.instance();
      if (i) {
        this.openSuspend(i);
      }
    },

    onResume: function () {
      var i = this.instance();
      if (i) {
        this.resumeInstance(i);
      }
    },

    /** Resolve: the address applications of this instance connect to. */
    onResolve: function () {
      var i = this.instance();
      if (!i) {
        return;
      }
      this.setBusy(true);
      this.resolveInstance(i).then(function (e) {
        MessageBox.information(this.text("resolvedText", [e.hostname || "—", e.privateIpAddress || "—", e.port || "—", e.name]),
          { title: this.text("resolvedTitle", [i.name]) });
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    onDeleteInstance: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      this.confirm("confirmDeleteInstance", [context.getProperty("name")]).then(function () {
        return context.delete().then(function () {
          this.toast("deleted");
          this.getRouter().navTo("instances", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onNewInstanceEndpoint: function () {
      var i = this.instance();
      if (i) {
        this.openEndpointDialog(i);
      }
    },

    onNewInstanceBinding: function () {
      var i = this.instance();
      if (!i) {
        return;
      }
      if (i.status !== "ready" || i.suspended) {
        this.toast("instanceNotReady", [i.name]);
        return;
      }
      this.openBindingDialog(i);
    }
  });
});
