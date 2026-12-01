/* global QUnit */
sap.ui.define(["uim/print/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons of the statuses", function (assert) {
    assert.strictEqual(formatter.state("printed"), "Success");
    assert.strictEqual(formatter.state("failed"), "Error");
    assert.strictEqual(formatter.state("paused"), "Warning");
    assert.strictEqual(formatter.state("nonsense"), "None");
    assert.strictEqual(formatter.icon("cancelled"), "sap-icon://decline");
  });

  QUnit.test("texts", function (assert) {
    assert.strictEqual(formatter.enumText("raw-socket"), "raw-socket", "without component: the value");
    assert.strictEqual(formatter.capabilities(true, true), "Color · Duplex");
    assert.strictEqual(formatter.capabilities(false, false), "");
    assert.deepEqual(formatter.splitList("pdf, zpl;text"), ["pdf", "zpl", "text"]);
    assert.strictEqual(formatter.join(["a", "b"]), "a, b");
    assert.ok(formatter.bytes(2048).length > 0);
    assert.strictEqual(formatter.bytes(null), "");
  });

  QUnit.test("KPI colours", function (assert) {
    assert.strictEqual(formatter.kpiColor("failedTasks", 2), "Error");
    assert.strictEqual(formatter.kpiColor("failedTasks", 0), "Neutral");
    assert.strictEqual(formatter.kpiColor("printedLast24h", 5), "Good");
    assert.strictEqual(formatter.kpiColor("pausedQueues", 1), "Critical");
  });
});
