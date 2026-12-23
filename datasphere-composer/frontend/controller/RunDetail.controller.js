sap.ui.define([
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "uim/datasphere/composer/controller/BaseController",
  "uim/datasphere/composer/model/models",
  "uim/datasphere/composer/model/session"
], function (Filter, FilterOperator, BaseController, models, session) {
  "use strict";

  /**
   * A composition run: its figures (records, profiles, matches, prevented
   * merges, merge rate), its findings (each opens its object), its log and
   * the profiles it created (only those of the latest run remain).
   */
  return BaseController.extend("uim.datasphere.composer.controller.RunDetail", {
    onInit: function () {
      this.attachPage("run", "pageRun", "figures", function (tab, args) {
        this.getModel("view").setProperty("/navKey", "runs");
        if (this._id !== args.id) {
          this._id = args.id;
          this.getModel("view").setProperty("/run", null);
          this.applyFilters("runProfilesTable", [new Filter("runId", FilterOperator.EQ, args.id)]);
        }
        this.load();
      });
    },

    load: function () {
      var view = this.getModel("view");
      return session.get(this.serviceUrl() + models.entityPath("Runs", this._id).substring(1), this.token()).then(function (r) {
        r.findingList = models.jsonList(r.findings);
        view.setProperty("/run", r);
        view.setProperty("/pageTitle", r.name);
      }, function (error) {
        this.showError(error);
        this.getRouter().navTo("runs", {}, true);
      }.bind(this));
    },

    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.load();
    },

    onRunAgain: function () {
      var run = this.getModel("view").getProperty("/run") || {};
      this.openRunDialog(models.list(run.dataProductIdsText));
    },

    onShowProfiles: function () {
      this.getRouter().navTo("run", { id: this._id, tab: "profiles" }, true);
    },

    onOpenProfile: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("profile", { id: row.id });
    }
  });
});
