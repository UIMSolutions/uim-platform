sap.ui.define([
  "uim/servicemanager/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Page (view name, route) → title and tables. */
  var PAGES = {
    instances: { title: "navInstances", tables: ["instancesTable"] },
    bindings: { title: "navBindings", tables: ["bindingsTable"] },
    catalog: { title: "navCatalog", tables: ["offeringsTable", "plansTable"] },
    brokers: { title: "navBrokers", tables: ["brokersTable"] },
    platforms: { title: "navPlatforms", tables: ["platformsTable"] },
    operations: { title: "navOperations", tables: ["operationsTable"] },
    labels: { title: "navLabels", tables: ["labelsTable"] }
  };

  /**
   * The list pages of the services and the registry (one view each, this
   * controller for all): search, status filter, create, edit, delete and the
   * actions of brokers and operations. The tables read their data on the
   * first visit of the page.
   */
  return BaseController.extend("uim.servicemanager.controller.Resources", {
    onInit: function () {
      var page = this._page = this.getView().getViewName().split(".").pop().toLowerCase();
      this.attachPage(page, PAGES[page].title, "", function () {
        this.applyQueries(PAGES[page].tables);
        this.onFilter();
        this.resumeTables(PAGES[page].tables);
      });
    },

    /** The status filter of the page (also set by the key figures and notifications). */
    onFilter: function () {
      var status = this.getModel("view").getProperty("/filter/" + this._page);
      if (status !== undefined && status !== this._status) {
        this._status = status;
        this.byId(this._page + "Table").getBinding("items").filter(this.eqFilters({ status: status }));
      }
    },

    // ── instances and bindings ────────────────────────────────────────────
    onInstancePress: function (event) {
      this.getRouter().navTo("instance", { id: event.getSource().getBindingContext().getProperty("id") });
    },

    onEditInstance: function () {
      var row = this.selectedObject("instancesTable");
      if (row) {
        this.loadEntity("ServiceInstances", row.id).then(this.openInstanceDialog.bind(this), this.showError.bind(this));
      }
    },

    onBindInstance: function () {
      var row = this.selectedObject("instancesTable");
      if (row) {
        this.openBindingDialog(row);
      }
    },

    // ── brokers ───────────────────────────────────────────────────────────
    onSyncCatalog: function () {
      var row = this.selectedObject("brokersTable");
      if (!row) {
        return;
      }
      this.invokeAction("SyncBrokerCatalog", { brokerId: row.id }).then(function (r) {
        this.toast("synced", [r.brokerName, r.offeringsCreated, r.offeringsUpdated, r.offeringsRemoved,
          r.plansCreated + r.plansUpdated]);
      }.bind(this), function (error) {
        this.refreshAll(); // the broker keeps the error
        this.showError(error);
      }.bind(this));
    },

    // ── operations ────────────────────────────────────────────────────────
    /** The selected operation if it is still running. */
    runningOperation: function () {
      var row = this.selectedObject("operationsTable");
      if (row && row.status !== "inProgress" && row.status !== "pending") {
        this.toast("operationFinal");
        return null;
      }
      return row;
    },

    onCompleteOperation: function () {
      var row = this.runningOperation();
      if (row) {
        this.invokeAction("CompleteOperation", { operationId: row.id, succeeded: true }).then(function (r) {
          this.toast("operationCompleted", [row.description, this.enumText(r.status)]);
        }.bind(this), this.showError.bind(this));
      }
    },

    onFailOperation: function () {
      var row = this.runningOperation();
      if (row) {
        this.openDialog("failOperation", { id: row.id, number: row.description });
      }
    },

    /** "Create · Service Instance" */
    operationText: function (type, resourceType) {
      return [this.enumText(type ? "op_" + type : ""), this.enumText(resourceType)].filter(Boolean).join(" · ");
    }
  });
});
