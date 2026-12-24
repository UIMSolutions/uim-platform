/* global QUnit */
sap.ui.define(["uim/solutionlifecycle/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("deployed"), "Success");
    assert.strictEqual(formatter.state("failed"), "Error");
    assert.strictEqual(formatter.state("running"), "Information");
    assert.strictEqual(formatter.state("aborted"), "Warning");
    assert.strictEqual(formatter.state("stopped"), "None");
    assert.strictEqual(formatter.state("suspended"), "Error");
    assert.strictEqual(formatter.state("nothing"), "None");
    assert.strictEqual(formatter.icon("solution"), "sap-icon://product");
    assert.strictEqual(formatter.icon("operationFailed"), "sap-icon://error");
    assert.strictEqual(formatter.icon("deploy"), "sap-icon://upload-to-cloud");
  });

  QUnit.test("numbers, KPIs and quotas", function (assert) {
    assert.strictEqual(formatter.num(""), null);
    assert.strictEqual(formatter.num(5), 5);
    assert.strictEqual(formatter.kpiColor("failedSolutions", 2), "Error");
    assert.strictEqual(formatter.kpiColor("updatesAvailable", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("successPercent", 60), "Good");
    assert.strictEqual(formatter.kpiColor("failedLast24h", 0), "Neutral");
    assert.strictEqual(formatter.quota(5, 10), "5 / 10");
    assert.strictEqual(formatter.quota(5, 0), "5 / ∞", "0: unlimited");
    assert.strictEqual(formatter.quotaPercent(5, 10), 50);
    assert.strictEqual(formatter.quotaPercent(5, 0), 0);
    assert.strictEqual(formatter.quotaState(8, 10), "Warning");
    assert.strictEqual(formatter.quotaState(10, 10), "Error");
    assert.strictEqual(formatter.quotaState(1, 10), "Success");
    assert.strictEqual(formatter.badge(0), "");
    assert.strictEqual(formatter.badge(120), "99+");
    assert.strictEqual(formatter.bytes(512), "512 B");
    assert.ok(formatter.bytes(2048).indexOf("KB") > 0);
    assert.ok(formatter.bytes(19870112).indexOf("MB") > 0);
    assert.strictEqual(formatter.duration(45), "45 s");
    assert.strictEqual(formatter.duration(125), "2 min 5 s");
    assert.strictEqual(formatter.duration(4200), "1 h 10 min");
    assert.strictEqual(formatter.duration(""), "");
  });

  QUnit.test("texts", function (assert) {
    assert.strictEqual(formatter.join(["a", "b"]), "a, b");
    assert.deepEqual(formatter.splitList("a, b"), ["a", "b"]);
    assert.strictEqual(formatter.prettyJson("{\"a\":1}"), "{\n  \"a\": 1\n}");
    assert.strictEqual(formatter.shortValue(new Array(100).join("x")).length, 80);
    assert.strictEqual(formatter.toDate(""), null);
    assert.ok(formatter.bool("true") && !formatter.bool(false));
  });
});
