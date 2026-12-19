sap.ui.define([
  "uim/integrationsuite/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Design time (Develop): integration packages (released, deprecated),
   * their integration flows (sender and receiver adapter, mapping, steps)
   * and message mappings. Flows are deployed, undeployed and tested with a
   * message (Operate); a row opens the flow with its runtime and messages.
   */
  return BaseController.extend("uim.integrationsuite.controller.Design", {
    onInit: function () {
      this.attachPage("design", "navDesign", "packages", function () {
        this.resumeTables(["mappingsTable"]);
        this.onPackageFilter();
        this.onFlowFilter();
      });
    },

    /** Prefill of the create dialogs: the package of the flow filter. */
    dialogPrefill: function (key) {
      var pkg = this.getModel("view").getProperty("/flwPackage");
      return (key === "flow" || key === "mapping") && pkg ? { packageId: pkg } : {};
    },

    // ── packages ──────────────────────────────────────────────────────────
    onPackageFilter: function () {
      this.applyFilters("packagesTable", this.eqFilters({ status: this.getModel("view").getProperty("/pkgStatus") }));
    },

    /** A package row shows its flows. */
    onPackageFlows: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.showFlows({ flwPackage: row.id }, true);
    },

    /** Release or deprecate the selected package. */
    onPackageStatus: function (event) {
      var status = event.getSource().data("status");
      var row = this.selectedObject("packagesTable");
      if (!row) {
        return;
      }
      this.setBusy(true);
      this.patchEntity("IntegrationPackages", row.id, { status: status }).then(function () {
        this.toast("statusChanged", [row.name, this.formatter.enumText.call(this, status)]);
        this.refreshAll();
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    // ── flows ─────────────────────────────────────────────────────────────
    onFlowFilter: function () {
      var view = this.getModel("view");
      var changes = view.getProperty("/flwChanges");
      this.applyFilters("flowsTable", this.eqFilters({ packageId: view.getProperty("/flwPackage"),
        runtimeStatus: view.getProperty("/flwRuntime"), undeployedChanges: changes === "true" ? true : "" }));
    },

    onChangesToggle: function (event) {
      this.getModel("view").setProperty("/flwChanges", event.getParameter("pressed") ? "true" : "");
      this.onFlowFilter();
    },

    onClearFlowFilters: function () {
      this.resetFilters({ flwPackage: "", flwRuntime: "", flwChanges: "" }, this.onFlowFilter);
    },

    onOpenFlow: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("flow", { id: row.id });
    },

    onDeploy: function () {
      var row = this.selectedObject("flowsTable");
      if (row) {
        this.deployFlow(row);
      }
    },

    onUndeploy: function () {
      var row = this.selectedObject("flowsTable");
      if (row) {
        this.undeployFlow(row);
      }
    },

    onSend: function () {
      var row = this.selectedObject("flowsTable");
      if (row) {
        this.openSend(row);
      }
    },

    // ── mappings ──────────────────────────────────────────────────────────
    onMappingActivate: function () {
      var row = this.selectedObject("mappingsTable");
      if (!row) {
        return;
      }
      this.setBusy(true);
      this.patchEntity("MessageMappings", row.id, { status: "active" }).then(function () {
        this.toast("statusChanged", [row.name, this.formatter.enumText.call(this, "active")]);
        this.refreshAll();
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    }
  });
});
