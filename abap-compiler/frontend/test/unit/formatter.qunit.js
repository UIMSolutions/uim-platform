/* global QUnit */
sap.ui.define(["uim/abap/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("failed"), "Error");
    assert.strictEqual(formatter.state("succeeded"), "Success");
    assert.strictEqual(formatter.state("warning"), "Warning");
    assert.strictEqual(formatter.state("notCompiled"), "None");
    assert.strictEqual(formatter.state("suspended"), "Error");
    assert.strictEqual(formatter.state("nothing"), "None");
    assert.strictEqual(formatter.icon("program"), "sap-icon://syntax");
    assert.strictEqual(formatter.icon("classPool"), "sap-icon://tree");
  });

  QUnit.test("numbers, KPIs and quotas", function (assert) {
    assert.strictEqual(formatter.num(""), null);
    assert.strictEqual(formatter.num(5), 5);
    assert.strictEqual(formatter.kpiColor("failedPrograms", 2), "Error");
    assert.strictEqual(formatter.kpiColor("warningsLast24h", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("compiledPrograms", 3), "Good");
    assert.strictEqual(formatter.kpiColor("programs", 0), "Neutral");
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
    assert.strictEqual(formatter.duration(850), "850 µs");
    assert.ok(formatter.duration(1500).indexOf("ms") > 0);
    assert.strictEqual(formatter.duration(""), "");
  });

  QUnit.test("texts", function (assert) {
    assert.strictEqual(formatter.join(["a", "b"]), "a, b");
    assert.deepEqual(formatter.splitList("a, b"), ["a", "b"]);
    assert.strictEqual(formatter.prettyJson("{\"a\":1}"), "{\n  \"a\": 1\n}");
    assert.strictEqual(formatter.shortValue(new Array(100).join("x")).length, 80);
    assert.strictEqual(formatter.toDate(""), null);
    assert.ok(formatter.bool("true") && !formatter.bool(false));
    assert.strictEqual(formatter.position(3, 7), "3:7", "without a component");
    assert.strictEqual(formatter.outcome(2, 1), "2 / 1", "without a component");
  });
});
