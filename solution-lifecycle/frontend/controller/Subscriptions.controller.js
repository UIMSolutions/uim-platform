sap.ui.define([
  "uim/solutionlifecycle/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Subscriptions to the solutions other tenants provide, and the offers:
   * subscribe (Deploy) and unsubscribe (Manage) start operations.
   */
  return BaseController.extend("uim.solutionlifecycle.controller.Subscriptions", {
    onInit: function () {
      this.attachPage("subscriptions", "navSubscriptions", "", function () {
        this.resumeTables(["offersTable"]);
        this.onFilter();
      });
      this.followOperations("subscriptions");
    },

    onFilter: function () {
      this.applyFilters("subscriptionsTable", this.eqFilters({ status: this.getModel("view").getProperty("/subStatus") }));
    },

    onClearFilter: function () {
      this.resetFilters({ subStatus: "" }, this.onFilter);
    },

    onUnsubscribe: function () {
      var row = this.selectedObject("subscriptionsTable");
      if (row) {
        this.unsubscribe(row);
      }
    },

    /** Subscribe to the offer of the row. */
    onSubscribe: function (event) {
      var offer = event.getSource().getBindingContext().getObject();
      this.openDialog("subscribe", { number: offer.mtaId, providerTenantId: offer.providerTenantId,
        providerMtaId: offer.mtaId, providerSpaceId: offer.providerSpaceId || "", mtaVersion: offer.mtaVersion });
    },

    /** Subscribe is offered to deployers for solutions not yet subscribed. */
    canSubscribe: function (canDeploy, subscribed) {
      return this.formatter.bool(canDeploy) && !this.formatter.bool(subscribed);
    }
  });
});
