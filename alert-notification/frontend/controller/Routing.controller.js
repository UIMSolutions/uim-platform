sap.ui.define([
  "uim/alertnotification/controller/BaseController",
  "sap/base/strings/formatMessage"
], function (BaseController, formatMessage) {
  "use strict";

  var TABLES = ["subscriptionsTable", "conditionsTable", "actionsTable"];

  /**
   * Routing configuration: subscriptions combine conditions (which events)
   * with actions (where to). Maintenance needs Configure; enabling,
   * disabling, snoozing and test deliveries need Operate.
   */
  return BaseController.extend("uim.alertnotification.controller.Routing", {
    onInit: function () {
      this.attachPage("routing", "navRouting", "subscriptions", function () {
        this.onSubscriptionFilter();
        this.onConditionFilter();
        this.onActionFilter();
        this.resumeTables(TABLES);
      });
    },

    // ── filters ───────────────────────────────────────────────────────────
    onSubscriptionFilter: function () {
      this.applyFilters("subscriptionsTable", this.eqFilters({
        state: this.getModel("view").getProperty("/subscriptionState")
      }));
    },

    onConditionFilter: function () {
      this.applyFilters("conditionsTable", this.eqFilters({
        propertyKey: this.getModel("view").getProperty("/conditionProperty")
      }));
    },

    onActionFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("actionsTable", this.eqFilters({
        type: view.getProperty("/actionType"),
        state: view.getProperty("/actionState")
      }));
    },

    // ── subscription state (enabled, disabled, snoozed) ───────────────────
    stateText: function (state, active, snoozedUntil) {
      return this.formatter.enumText.call(this, this.formatter.subscriptionState(state, active, snoozedUntil));
    },

    stateColor: function (state, active, snoozedUntil) {
      return this.formatter.state(this.formatter.subscriptionState(state, active, snoozedUntil));
    },

    stateIcon: function (state, active, snoozedUntil) {
      return this.formatter.icon(this.formatter.subscriptionState(state, active, snoozedUntil));
    },

    /** "until 14:30" / "Last failure 5 minutes ago" from an i18n pattern with {0}. */
    untilText: function (pattern, value) {
      return value ? formatMessage(pattern || "{0}", [this.formatter.relativeTime(value)]) : "";
    },

    // ── operations ────────────────────────────────────────────────────────
    /** Enable a disabled or disable an enabled subscription or action (customData: table, action). */
    onToggleState: function (event) {
      var source = event.getSource();
      var row = this.selectedObject(source.data("table"));
      if (!row) {
        return;
      }
      var to = row.state === "enabled" ? "disabled" : "enabled";
      this.invokeAction(source.data("action"), { id: row.id, state: to }).then(function (r) {
        this.toast("statusChanged", [r.name, this.formatter.enumText.call(this, r.state)]);
      }.bind(this), this.showError.bind(this));
    },

    /** Pause a subscription for a while (or resume a snoozed one). */
    onSnooze: function () {
      var row = this.selectedObject("subscriptionsTable");
      if (row) {
        this.openDialog("snooze", { id: row.id, number: row.name, until: row.snoozedUntil || "" });
      }
    },

    /** Snooze dialog: resume at once (minutes 0). */
    onResume: function () {
      this.getModel("view").setProperty("/form/snooze/minutes", "0");
      this.onSave();
    },

    /** Send a test notification through the selected action (one attempt, not counted in the KPIs). */
    onTestAction: function () {
      var row = this.selectedObject("actionsTable");
      if (!row) {
        return;
      }
      this.invokeAction("TestAction", { id: row.id }).then(function (d) {
        this.toast(d.status === "delivered" ? "testDelivered" : "testFailed", [row.name, d.message || ""]);
      }.bind(this), this.showError.bind(this));
    },

    /** Row press or button: the deliveries of the subscription. */
    onSubscriptionDeliveries: function (event) {
      var row = this.pressedRow(event, "subscriptionsTable");
      if (row) {
        this.showDeliveries("all", { deliverySubscription: row.id }, row.name);
      }
    },

    /** Row press or button: the deliveries through the action. */
    onActionDeliveries: function (event) {
      var row = this.pressedRow(event, "actionsTable");
      if (row) {
        this.showDeliveries("all", { deliveryAction: row.id }, row.name);
      }
    }
  });
});
