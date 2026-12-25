sap.ui.define([
  "uim/postgres/controller/BaseController",
  "uim/postgres/model/models"
], function (BaseController, models) {
  "use strict";

  /** The tabs of what belongs to the instance (keys of models.RESOURCES). */
  var CHILDREN = ["bindings", "databaseUsers", "extensions", "backupPolicies", "maintenanceWindows", "configurations"];

  /**
   * One PostgreSQL instance: its details and, in tabs, its bindings,
   * database users, extensions, backup policy, maintenance window and
   * engine settings (the same tables as the list pages, filtered by the
   * instance).
   */
  return BaseController.extend("uim.postgres.controller.InstanceDetail", {
    onInit: function () {
      this.attachPage("instance", "instanceTitle", "info", function (tab, args) {
        this._id = args.id;
        this.getModel("view").setProperty("/instanceId", args.id);
        this.getView().bindElement({ path: models.entityPath("Instances", args.id), events: {
          dataReceived: function (event) {
            if (event.getParameter("error")) {
              this.getRouter().navTo("instances", {}, true);
            }
          }.bind(this)
        } });
        var filters = this.eqFilters({ instanceId: args.id });
        CHILDREN.forEach(function (name) {
          this.applyFilters(models.RESOURCES[name].table, filters);
        }.bind(this));
      }, "instances");
    },

    /** Re-read the instance too: its figures change with what belongs to it. */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      var context = this.getView().getBindingContext();
      if (context) {
        context.refresh();
      }
    },

    /** Run a method with the complete instance. */
    withInstance: function (run) {
      var context = this.getView().getBindingContext();
      if (context) {
        this.requestRow(context).then(run.bind(this), this.showError.bind(this));
      }
    },

    onEditInstance: function () {
      this.editEntity("instance", models.entityPath("Instances", this._id));
    },

    onActivate: function () {
      this.withInstance(function (instance) { this.openOperation("activateInstance", instance); });
    },

    onStart: function () {
      this.withInstance(function (instance) { this.operate("StartInstance", instance); });
    },

    onStop: function () {
      this.withInstance(function (instance) { this.operate("StopInstance", instance); });
    },

    onInstanceState: function () {
      this.withInstance(function (instance) { this.openState("instances", instance); });
    },

    onDeleteInstance: function () {
      var context = this.getView().getBindingContext();
      if (context) {
        this.deleteContext(context, "confirmDeleteInstance").then(function () {
          this.getRouter().navTo("instances", {}, true);
        }.bind(this));
      }
    }
  });
});
