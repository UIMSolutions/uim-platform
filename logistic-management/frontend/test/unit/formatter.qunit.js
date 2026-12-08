/* global QUnit */
sap.ui.define(["uim/logistics/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("active"), "Success");
    assert.strictEqual(formatter.state("suspended"), "Error");
    assert.strictEqual(formatter.state("inTransit"), "Warning");
    assert.strictEqual(formatter.state("delivered"), "Success");
    assert.strictEqual(formatter.state("nonsense"), "None");
    assert.strictEqual(formatter.icon("air"), "sap-icon://flight");
    assert.strictEqual(formatter.icon("inbound"), "sap-icon://journey-arrive");
  });

  QUnit.test("texts", function (assert) {
    assert.strictEqual(formatter.enumText("inTransit"), "inTransit", "without component: the value");
    assert.deepEqual(formatter.splitList("road, rail;air"), ["road", "rail", "air"]);
    assert.strictEqual(formatter.join(["a", "b"]), "a, b");
    assert.strictEqual(formatter.route("Hamburg", "Munich"), "Hamburg → Munich");
    assert.strictEqual(formatter.route("", ""), "");
    assert.strictEqual(formatter.address("Main St 1", "12345", "Springfield", "US"), "Main St 1, 12345 Springfield, US");
    assert.strictEqual(formatter.address("", "", "Hamburg", ""), "Hamburg");
    assert.strictEqual(formatter.load(0, 0), "");
    assert.ok(/^6,000 kg/.test(formatter.load("6,000", "12")), "formatted texts of typed V4 bindings");
    assert.strictEqual(formatter.count("1,234"), "1,234");
    assert.strictEqual(formatter.percent("50"), 50);
    assert.strictEqual(formatter.progressText("3", "1"), "2 / 3");
    assert.ok(/kg · 9\.5 m³$/.test(formatter.load(1170, 9.5)));
    assert.strictEqual(formatter.difference(-2), "-2");
    assert.strictEqual(formatter.difference(0), "");
    assert.ok(formatter.quantityUnit(12, "PC").indexOf("PC") > 0);
    assert.strictEqual(formatter.plannedDate("soon"), "soon", "texts that are no date stay as they are");
    assert.ok(formatter.plannedDate("2026-12-24").length > 0);
    assert.strictEqual(formatter.prettyJson("{\"a\":1}"), "{\n  \"a\": 1\n}");
  });

  QUnit.test("KPI colours", function (assert) {
    assert.strictEqual(formatter.kpiColor("overdueDeliveries", 2), "Error");
    assert.strictEqual(formatter.kpiColor("overdueDeliveries", 0), "Neutral");
    assert.strictEqual(formatter.kpiColor("confirmedTasksLast24h", 5), "Good");
    assert.strictEqual(formatter.kpiColor("warningsLast24h", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("openDeliveries", 3), "Neutral");
  });
});
