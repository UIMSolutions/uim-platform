sap.ui.define([
  "uim/alertnotification/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/base/strings/formatMessage"
], function (BaseController, Filter, FilterOperator, MessageBox, formatMessage) {
  "use strict";

  /**
   * Deliveries: one per event and action (plus test deliveries). Tabs:
   * all, the stored events (store actions, the "matched events" of SAP
   * Alert Notification) and the undelivered ones (failed for good). A
   * context (event, subscription or action) limits the list; failed
   * deliveries can be retried (Operate).
   */
  return BaseController.extend("uim.alertnotification.controller.Deliveries", {
    onInit: function () {
      this.attachPage("deliveries", "navDeliveries", "all", function () {
        this.onDeliveryFilter();
      });
    },

    onDeliveryFilter: function () {
      var view = this.getModel("view");
      var tab = view.getProperty("/tab");
      var filters = this.eqFilters({
        status: tab === "undelivered" ? "failed" : tab === "all" ? view.getProperty("/deliveryStatus") : "",
        actionId: tab === "stored" ? "" : view.getProperty("/deliveryAction"),
        subscriptionId: view.getProperty("/deliverySubscription"),
        eventId: view.getProperty("/deliveryEvent")
      });
      if (tab === "stored") {
        filters.push(new Filter("stored", FilterOperator.EQ, true));
      }
      this.applyFilters("deliveriesTable", filters);
    },

    /** Picking an action in the toolbar replaces a context of another kind. */
    onActionSelect: function () {
      var view = this.getModel("view");
      view.setProperty("/deliveryEvent", "");
      view.setProperty("/deliverySubscription", "");
      view.setProperty("/deliveryContext", "");
      this.onDeliveryFilter();
    },

    /** Drop the event / subscription / action limit. */
    onClearContext: function () {
      this.resetFilters({ deliveryEvent: "", deliverySubscription: "", deliveryAction: "", deliveryContext: "" },
        this.onDeliveryFilter);
    },

    /** "Next attempt in 2 minutes" */
    whenText: function (pattern, value) {
      return value ? formatMessage(pattern || "{0}", [this.formatter.relativeTime(value)]) : "";
    },

    /** Deliver a failed delivery once more (one attempt, the fallback is not tried again). */
    onRetry: function () {
      var row = this.selectedObject("deliveriesTable");
      if (!row) {
        return;
      }
      if (row.status !== "failed") {
        this.toast("retryOnlyFailed");
        return;
      }
      this.invokeAction("RetryDelivery", { id: row.id }).then(function (d) {
        this.toast(d.status === "delivered" ? "retryDelivered" : "retryFailed", [row.actionName, d.message || ""]);
      }.bind(this), this.showError.bind(this));
    },

    onDeliveryDetails: function () {
      var d = this.selectedObject("deliveriesTable");
      if (!d) {
        return;
      }
      var f = this.formatter;
      var dash = function (v) { return v || "—"; };
      var lines = [
        this.text("colEvent") + ": " + d.subject + " (" + d.eventType + ", " + f.enumText.call(this, d.severity) + ")",
        this.text("colSubscription") + ": " + (d.test ? this.text("testDelivery") : dash(d.subscriptionName)),
        this.text("colAction") + ": " + d.actionName + " (" + f.enumText.call(this, d.actionType) + ")" +
          (d.viaFallback ? " · " + this.text("viaFallback") : ""),
        this.text("colStatus") + ": " + f.enumText.call(this, d.status) + " · " + this.text("colAttempts") + ": " + d.attempts,
        this.text("colLastAttempt") + ": " + dash(f.dateTime(d.lastAttemptAt)),
        this.text("colNextAttempt") + ": " + dash(f.dateTime(d.nextAttemptAt)),
        this.text("colDeliveredAt") + ": " + dash(f.dateTime(d.deliveredAt)),
        "",
        dash(d.message)
      ];
      MessageBox.information(lines.join("\n"), { title: this.text("delivery"), contentWidth: "34rem" });
    }
  });
});
