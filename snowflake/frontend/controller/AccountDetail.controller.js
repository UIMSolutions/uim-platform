sap.ui.define([
  "uim/snowflake/controller/BaseController",
  "uim/snowflake/model/models"
], function (BaseController, models) {
  "use strict";

  /** The tabs of what lives in the account (keys of models.RESOURCES). */
  var CHILDREN = ["connectors", "warehouses", "databases", "shares", "snowflakeRoles"];

  /**
   * One Snowflake account: its details and, in tabs, its connectors,
   * warehouses, databases, data product shares and roles (the same tables
   * as the list pages, filtered by the account).
   */
  return BaseController.extend("uim.snowflake.controller.AccountDetail", {
    onInit: function () {
      this.attachPage("account", "accountTitle", "info", function (tab, args) {
        this._id = args.id;
        this.getModel("view").setProperty("/accountId", args.id);
        this.getView().bindElement({ path: models.entityPath("Accounts", args.id), events: {
          dataReceived: function (event) {
            if (event.getParameter("error")) {
              this.getRouter().navTo("accounts", {}, true);
            }
          }.bind(this)
        } });
        var filters = this.eqFilters({ accountId: args.id });
        CHILDREN.forEach(function (name) {
          this.applyFilters(models.RESOURCES[name].table, filters);
        }.bind(this));
      }, "accounts");
    },

    /** Re-read the account too: its figures change with what lives in it. */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      var context = this.getView().getBindingContext();
      if (context) {
        context.refresh();
      }
    },

    /** Run a method with the complete account. */
    withAccount: function (run) {
      var context = this.getView().getBindingContext();
      if (context) {
        this.requestRow(context).then(run.bind(this), this.showError.bind(this));
      }
    },

    onEditAccount: function () {
      this.editEntity("account", models.entityPath("Accounts", this._id));
    },

    onActivate: function () {
      this.withAccount(function (account) { this.openOperation("activateAccount", account); });
    },

    onSuspend: function () {
      this.withAccount(function (account) { this.operate("SuspendAccount", account); });
    },

    onAccountState: function () {
      this.withAccount(function (account) { this.openState("accounts", account); });
    },

    onDeleteAccount: function () {
      var context = this.getView().getBindingContext();
      if (context) {
        this.deleteContext(context, "confirmDeleteAccount").then(function () {
          this.getRouter().navTo("accounts", {}, true);
        }.bind(this));
      }
    }
  });
});
