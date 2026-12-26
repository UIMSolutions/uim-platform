/* global QUnit */
sap.ui.define(["uim/servicemanager/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("created"), "Success");
    assert.strictEqual(formatter.state("creating"), "Information");
    assert.strictEqual(formatter.state("deleting"), "Warning");
    assert.strictEqual(formatter.state("registrationFailed"), "Error");
    assert.strictEqual(formatter.state("unknown"), "None");
    assert.strictEqual(formatter.icon("instance"), "sap-icon://product");
    assert.strictEqual(formatter.icon("brokerFailed"), "sap-icon://disconnected");
    assert.strictEqual(formatter.statusIcon("failed"), "sap-icon://error");
    assert.strictEqual(formatter.statusIcon("inactive"), "");
  });

  QUnit.test("enumText splits camelCase without a translation", function (assert) {
    assert.strictEqual(formatter.enumText("cloudFoundry"), "Cloud Foundry");
    assert.strictEqual(formatter.enumText("inProgress"), "In Progress");
    assert.strictEqual(formatter.enumText(""), "");
  });

  QUnit.test("numbers, KPIs and quotas", function (assert) {
    assert.strictEqual(formatter.num(""), null);
    assert.strictEqual(formatter.num(5), 5);
    assert.strictEqual(formatter.count(0), "0");
    assert.strictEqual(formatter.count(undefined), "");
    assert.strictEqual(formatter.limit(0), "∞");
    assert.strictEqual(formatter.limit(10), "10");
    assert.strictEqual(formatter.kpiColor("failedInstances", 2), "Error");
    assert.strictEqual(formatter.kpiColor("failedOperations", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("readyInstances", 3), "Good");
    assert.strictEqual(formatter.kpiColor("instances", 0), "Neutral");
    assert.strictEqual(formatter.quota(5, 10), "5 / 10");
    assert.strictEqual(formatter.quota(5, 0), "5 / ∞", "0: unlimited");
    assert.strictEqual(formatter.quotaPercent(5, 10), 50);
    assert.strictEqual(formatter.quotaState(8, 10), "Warning");
    assert.strictEqual(formatter.quotaState(10, 10), "Error");
    assert.strictEqual(formatter.badge(0), "");
    assert.strictEqual(formatter.badge(120), "99+");
  });

  QUnit.test("texts", function (assert) {
    assert.strictEqual(formatter.join(["a", "b"]), "a, b");
    assert.deepEqual(formatter.splitList("a, b"), ["a", "b"]);
    assert.strictEqual(formatter.prettyJson("{\"a\":1}"), "{\n  \"a\": 1\n}");
    assert.strictEqual(formatter.prettyJson("not json"), "not json");
    assert.ok(formatter.bool("true") && !formatter.bool(false));
  });
});
