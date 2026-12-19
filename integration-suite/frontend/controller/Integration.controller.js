sap.ui.define([
  "uim/integrationsuite/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Integration (Configure): webhooks that get the events of the service
   * (deployments, failed messages, API and queue events; three failed deliveries in a
   * row mark a webhook as failing) and service accounts, the technical
   * clients of the REST and OData API (client credentials at /auth/token;
   * the secret is shown once).
   */
  return BaseController.extend("uim.integrationsuite.controller.Integration", {
    onInit: function () {
      this.attachPage("integration", "navIntegration", "webhooks", function () {
        this.resumeTables(["webhooksTable"]);
        this.onAccountFilter();
      });
    },

    onAccountFilter: function () {
      this.applyFilters("accountsTable", this.eqFilters({ status: this.getModel("view").getProperty("/accStatus") }));
    },

    /** "Active", or "Expired" for an active account past its expiry (not usable). */
    accountText: function (status, usable) {
      return status === "active" && !this.formatter.bool(usable) ? this.text("notUsable")
        : this.formatter.enumText.call(this, status);
    },

    /** A test delivery (event "webhook.test"); the result is recorded on the webhook. */
    onTestWebhook: function () {
      var row = this.selectedObject("webhooksTable");
      if (!row) {
        return;
      }
      this.invokeAction("TestWebhook", { id: row.id }).then(function (w) {
        this.toast(w.lastError ? "testFailed" : "testDelivered", [w.name, w.lastStatus, w.lastError || ""]);
      }.bind(this), this.showError.bind(this));
    },

    /** A new secret: the old one stops working at once. */
    onRotate: function () {
      var row = this.selectedObject("accountsTable");
      if (!row) {
        return;
      }
      this.confirm("confirmRotate", [row.name]).then(function () {
        this.invokeAction("RotateSecret", { id: row.id }).then(this.showSecret.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
