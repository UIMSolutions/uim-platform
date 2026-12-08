/* global QUnit */
sap.ui.define(["uim/alertnotification/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("delivered"), "Success");
    assert.strictEqual(formatter.state("undelivered"), "Error");
    assert.strictEqual(formatter.state("partial"), "Warning");
    assert.strictEqual(formatter.state("fatal"), "Error");
    assert.strictEqual(formatter.state("nonsense"), "None");
    assert.strictEqual(formatter.icon("email"), "sap-icon://email");
    assert.strictEqual(formatter.icon("snoozed"), "sap-icon://bed");
  });

  QUnit.test("routing texts", function (assert) {
    assert.strictEqual(formatter.enumText("pagerDuty"), "pagerDuty", "without component: the value");
    assert.strictEqual(formatter.subscriptionState("enabled", false, "2026-12-08T14:00:00Z"), "snoozed");
    assert.strictEqual(formatter.subscriptionState("enabled", true, null), "enabled");
    assert.strictEqual(formatter.subscriptionState("disabled", false, null), "disabled");
    assert.strictEqual(formatter.conditionText("severity", null, "greaterThan", "warning"), "severity > warning");
    assert.strictEqual(formatter.conditionText("tag", "env", "equals", "prod"), "tag env = prod");
    assert.strictEqual(formatter.conditionText("region", null, "exists", ""), "region exists");
    assert.strictEqual(formatter.destination("slack", "https://hooks.slack.example.com/T1/B2"), "hooks.slack.example.com");
    assert.strictEqual(formatter.destination("email", "ops@example.com"), "ops@example.com");
    assert.strictEqual(formatter.minutes(15), "15 min");
    assert.strictEqual(formatter.minutes("240"), "4 h");
    assert.strictEqual(formatter.minutes(10080), "7 d");
  });

  QUnit.test("deliveries and KPIs", function (assert) {
    assert.strictEqual(formatter.deliveryProgress(3, 4), "3 / 4");
    assert.strictEqual(formatter.deliveryProgress(0, 0), "");
    assert.strictEqual(formatter.deliveryPercent("1", "4"), 25, "formatted texts of typed V4 bindings");
    assert.strictEqual(formatter.deliveryState(1, 0), "Error");
    assert.strictEqual(formatter.deliveryState(0, 2), "Information");
    assert.strictEqual(formatter.deliveryState(0, 0), "Success");
    assert.strictEqual(formatter.kpiColor("failedDeliveries", 1), "Error");
    assert.strictEqual(formatter.kpiColor("failedDeliveries", 0), "Neutral");
    assert.strictEqual(formatter.kpiColor("activeSubscriptions", 2), "Good");
    assert.strictEqual(formatter.kpiColor("unmatchedEvents", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("deliveryRatePercent", 100), "Good");
    assert.strictEqual(formatter.kpiColor("deliveryRatePercent", 50), "Error");
    assert.strictEqual(formatter.kpiColor("conditions", 9), "Neutral");
    assert.strictEqual(formatter.percentText("80"), "80 %");
    assert.deepEqual(formatter.splitList("a, b;c"), ["a", "b", "c"]);
    assert.strictEqual(formatter.prettyJson("{\"a\":1}"), "{\n  \"a\": 1\n}");
  });
});
