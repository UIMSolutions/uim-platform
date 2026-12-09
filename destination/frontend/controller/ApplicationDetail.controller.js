sap.ui.define([
  "uim/applicationvulnerability/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "uim/applicationvulnerability/model/models"
], function (BaseController, Filter, FilterOperator, models) {
  "use strict";

  var APP_SELECT = "id,name,description,environment,criticality,runtime,space,repository,owner,labels,labelsText,"
    + "lastScannedAt,componentCount,activeFindings,criticalCount,highCount,mediumCount,lowCount,overdueCount,riskScore,"
    + "riskLevel,updatedAt,updatedBy";

  var TABLES = ["appFindingsTable", "componentsTable", "scansTable"];

  /**
   * One application: header with its risk, scan and import (Scan), edit and
   * delete (Configure); tabs with its findings (status, assignee, exception
   * requests: Remediate), its components (the software bill of materials)
   * and the history of its scans.
   */
  return BaseController.extend("uim.applicationvulnerability.controller.ApplicationDetail", {
    onInit: function () {
      this.getModel("view").setProperty("/appFindingScope", "active");
      this.attachPage("application", "navApplications", "findings", function (tab, args) {
        this.showApplication(args.id);
      }, "applications");
    },

    showApplication: function (id) {
      var view = this.getModel("view");
      if (id !== this._appId) {
        view.setProperty("/detail", {});
      }
      this._appId = id;
      if (this._appBinding) {
        this._appBinding.destroy();
      }
      this._appBinding = this.getModel().bindContext(models.entityPath("Applications", id), null, { $select: APP_SELECT });
      this.applyFindingFilter();
      this.applyFilters("componentsTable", [new Filter("applicationId", FilterOperator.EQ, id)]);
      this.applyFilters("scansTable", [new Filter("applicationId", FilterOperator.EQ, id)]);
      return this.loadApplication();
    },

    /** Read the application into the view model (the header binds to /detail). */
    loadApplication: function () {
      var view = this.getModel("view");
      var binding = this._appBinding;
      if (!binding) {
        return Promise.resolve();
      }
      return binding.getBoundContext().requestObject().then(function (app) {
        if (binding !== this._appBinding || !app) {
          return;
        }
        view.setProperty("/detail", Object.assign({}, app));
        view.setProperty("/pageTitle", app.name);
      }.bind(this), function (error) {
        view.setProperty("/detail", {});
        this.showError(error);
        if (error.status === 404) {
          this.getRouter().navTo("applications", {}, true);
        }
      }.bind(this));
    },

    /** Everything bound to OData plus the application of the header. */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.loadApplication();
    },

    /** Highest severity of the open findings of a component ("" without findings). */
    componentSeverity: function (severity, active) {
      return this.formatter.num(active) ? this.enumText(severity) : "";
    },

    /** The tabs keep the application in the URL. */
    onTabSelect: function (event) {
      this.getRouter().navTo("application", { id: this._appId, tab: event.getParameter("key") }, true);
    },

    onFindingScope: function () {
      this.applyFindingFilter();
    },

    applyFindingFilter: function () {
      var filters = [new Filter("applicationId", FilterOperator.EQ, this._appId)];
      if (this.getModel("view").getProperty("/appFindingScope") === "active") {
        filters.push(new Filter("active", FilterOperator.EQ, true));
      }
      this.applyFilters("appFindingsTable", filters);
    },

    /** New components belong to this application, in the ecosystem of its runtime. */
    dialogPrefill: function (key) {
      var app = this.getModel("view").getProperty("/detail") || {};
      return key === "component" ? { applicationId: app.id, ecosystem: this.defaultEcosystem(app.runtime) } : {};
    },

    onScan: function () {
      this.runScan(this.getModel("view").getProperty("/detail")).then(function () {
        this.getRouter().navTo("application", { id: this._appId, tab: "findings" }, true);
      }.bind(this), function () { /* shown */ });
    },

    onImport: function () {
      this.openImport(this.getModel("view").getProperty("/detail"));
    },

    onEditApplication: function () {
      this.editRow("application", this.getModel("view").getProperty("/detail"));
    },

    onDeleteApplication: function () {
      var app = this.getModel("view").getProperty("/detail");
      this.confirm("confirmDeleteApplication", [app.name, app.componentCount || 0]).then(function () {
        return this._appBinding.getBoundContext().delete().then(function () {
          this.toast("deleted");
          this._appBinding = null;
          this.getRouter().navTo("applications", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onBackToApplications: function () {
      this.getRouter().navTo("applications");
    }
  });
});
