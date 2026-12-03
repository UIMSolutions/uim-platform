/* global QUnit */
sap.ui.define(["uim/responsibility/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("active"), "Success");
    assert.strictEqual(formatter.state("noAgentFound"), "Warning");
    assert.strictEqual(formatter.state("error"), "Error");
    assert.strictEqual(formatter.state("nonsense"), "None");
    assert.strictEqual(formatter.icon("hierarchical"), "sap-icon://org-chart");
    assert.strictEqual(formatter.icon("site"), "sap-icon://building");
  });

  QUnit.test("texts", function (assert) {
    assert.strictEqual(formatter.enumText("teamBased"), "teamBased", "without component: the value");
    assert.deepEqual(formatter.splitList("responsible, accountable;x"), ["responsible", "accountable", "x"]);
    assert.strictEqual(formatter.join(["a", "b"]), "a, b");
    assert.strictEqual(formatter.micros(363), "363 µs");
    assert.strictEqual(formatter.micros(1534), "1.5 ms");
    assert.strictEqual(formatter.validity("2026-01-01", ""), "2026-01-01 – …");
    assert.strictEqual(formatter.validity("", ""), "");
    assert.strictEqual(formatter.prettyJson("{\"a\":1}"), "{\n  \"a\": 1\n}");
  });

  QUnit.test("KPI colours", function (assert) {
    assert.strictEqual(formatter.kpiColor("failedDeterminationsLast24h", 2), "Error");
    assert.strictEqual(formatter.kpiColor("failedDeterminationsLast24h", 0), "Neutral");
    assert.strictEqual(formatter.kpiColor("determinationsLast24h", 5), "Good");
    assert.strictEqual(formatter.kpiColor("warningsLast24h", 1), "Critical");
  });
});
