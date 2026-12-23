/* global QUnit */
sap.ui.define(["uim/healthfhir/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("entered-in-error"), "Error");
    assert.strictEqual(formatter.state("final"), "Success");
    assert.strictEqual(formatter.state("in-progress"), "Warning");
    assert.strictEqual(formatter.state("suspended"), "Error");
    assert.strictEqual(formatter.state("nothing"), "None");
    assert.strictEqual(formatter.icon("patient"), "sap-icon://person-placeholder");
    assert.strictEqual(formatter.icon("criticalResult"), "sap-icon://alert");
  });

  QUnit.test("numbers, KPIs and quotas", function (assert) {
    assert.strictEqual(formatter.num(""), null);
    assert.strictEqual(formatter.num(5), 5);
    assert.strictEqual(formatter.kpiColor("criticalObservationsLast7d", 2), "Error");
    assert.strictEqual(formatter.kpiColor("abnormalObservationsLast7d", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("activePatients", 3), "Good");
    assert.strictEqual(formatter.kpiColor("patients", 0), "Neutral");
    assert.strictEqual(formatter.quota(5, 10), "5 / 10");
    assert.strictEqual(formatter.quota(5, 0), "5 / ∞", "0: unlimited");
    assert.strictEqual(formatter.quotaPercent(5, 10), 50);
    assert.strictEqual(formatter.quotaState(8, 10), "Warning");
    assert.strictEqual(formatter.quotaState(10, 10), "Error");
    assert.strictEqual(formatter.badge(0), "");
    assert.strictEqual(formatter.badge(120), "99+");
  });

  QUnit.test("FHIR dates, age, ranges, addresses", function (assert) {
    assert.strictEqual(formatter.fhirDate("1964"), "1964", "partial dates stay partial");
    assert.strictEqual(formatter.fhirDate("1964-08"), "08/1964");
    assert.ok(formatter.fhirDate("1964-08-12").indexOf("1964") >= 0, "a date: " + formatter.fhirDate("1964-08-12"));
    assert.ok(/\d{1,2}:\d{2}/.test(formatter.fhirDate("2026-12-21T10:00:00Z")), "a dateTime shows the time");
    assert.strictEqual(formatter.fhirDate(""), "");
    var now = new Date(2026, 7, 11);
    assert.strictEqual(formatter.age("1964-08-12", now), "61", "the birthday is tomorrow");
    assert.strictEqual(formatter.age("1964-08-11", now), "62");
    assert.strictEqual(formatter.age("", now), "");
    assert.strictEqual(formatter.range("4", "6"), "4 – 6");
    assert.strictEqual(formatter.range("4", null), "≥ 4");
    assert.strictEqual(formatter.range("", "6"), "≤ 6");
    assert.strictEqual(formatter.address("Musterallee 1", "01234", "Musterstadt", "", "DE"), "Musterallee 1, 01234 Musterstadt, DE");
  });

  QUnit.test("texts", function (assert) {
    assert.strictEqual(formatter.join(["a", "b"]), "a, b");
    assert.deepEqual(formatter.splitList("a, b"), ["a", "b"]);
    assert.strictEqual(formatter.prettyJson("{\"a\":1}"), "{\n  \"a\": 1\n}");
    assert.strictEqual(formatter.shortValue(new Array(100).join("x")).length, 80);
    assert.ok(formatter.bool("true") && !formatter.bool(false));
  });
});
