/* global QUnit */
sap.ui.define(["uim/responsibility/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("running"), "Success");
    assert.strictEqual(formatter.state("failed"), "Error");
    assert.strictEqual(formatter.state("timedOut"), "Error");
    assert.strictEqual(formatter.state("staging"), "Warning");
    assert.strictEqual(formatter.state("nonsense"), "None");
    assert.strictEqual(formatter.icon("cancelled"), "sap-icon://decline");
    assert.strictEqual(formatter.icon("production"), "sap-icon://shipping-status");
  });

  QUnit.test("texts and durations", function (assert) {
    assert.strictEqual(formatter.enumText("spark-jar"), "spark-jar", "without component: the value");
    assert.deepEqual(formatter.splitList("team=bi, env=dev;x"), ["team=bi", "env=dev", "x"]);
    assert.strictEqual(formatter.join(["a", "b"]), "a, b");
    assert.strictEqual(formatter.duration(59), "0:59");
    assert.strictEqual(formatter.duration(3725), "1:02:05");
    assert.strictEqual(formatter.duration(null), "");
    assert.ok(formatter.bytes(2048).length > 0);
    assert.strictEqual(formatter.prettyJson("{\"a\":1}"), "{\n  \"a\": 1\n}");
  });

  QUnit.test("KPI colours", function (assert) {
    assert.strictEqual(formatter.kpiColor("failedRunsLast24h", 2), "Error");
    assert.strictEqual(formatter.kpiColor("failedRunsLast24h", 0), "Neutral");
    assert.strictEqual(formatter.kpiColor("succeededRunsLast24h", 5), "Good");
    assert.strictEqual(formatter.kpiColor("activeRuns", 1), "Critical");
  });
});
