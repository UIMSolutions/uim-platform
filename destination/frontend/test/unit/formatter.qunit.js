/* global QUnit */
sap.ui.define(["uim/applicationvulnerability/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states, severities and icons", function (assert) {
    assert.strictEqual(formatter.state("open"), "Error");
    assert.strictEqual(formatter.state("resolved"), "Success");
    assert.strictEqual(formatter.state("production"), "Error");
    assert.strictEqual(formatter.state("unknown"), "None");
    assert.strictEqual(formatter.severityState("critical"), "Indication01");
    assert.strictEqual(formatter.severityState("none"), "None");
    assert.ok(formatter.severityRank("critical") > formatter.severityRank("high"));
    assert.strictEqual(formatter.icon("finding"), "sap-icon://quality-issue");
  });

  QUnit.test("numbers and KPIs", function (assert) {
    assert.strictEqual(formatter.num(""), null);
    assert.strictEqual(formatter.num(5), 5);
    assert.strictEqual(formatter.cvss(9.8), "9.8");
    assert.strictEqual(formatter.cvss(10), "10.0");
    assert.strictEqual(formatter.cvss(0), "");
    assert.strictEqual(formatter.kpiColor("criticalFindings", 2), "Error");
    assert.strictEqual(formatter.kpiColor("pendingExceptions", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("resolvedLast30Days", 3), "Good");
    assert.strictEqual(formatter.kpiColor("applications", 0), "Neutral");
    assert.strictEqual(formatter.severityCounts(1, 2, 0, 3), "1 / 2 / 0 / 3");
    assert.strictEqual(formatter.share(1, 4), 25);
    assert.strictEqual(formatter.badge(0), "");
    assert.strictEqual(formatter.badge(120), "99+");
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
