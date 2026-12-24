/* global QUnit */
sap.ui.define(["uim/situationautomation/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("escalated"), "Error");
    assert.strictEqual(formatter.state("resolved"), "Success");
    assert.strictEqual(formatter.state("open"), "Warning");
    assert.strictEqual(formatter.state("dismissed"), "None");
    assert.strictEqual(formatter.state("critical"), "Error");
    assert.strictEqual(formatter.state("suspended"), "Error");
    assert.strictEqual(formatter.state("nothing"), "None");
    assert.strictEqual(formatter.icon("template"), "sap-icon://document-text");
    assert.strictEqual(formatter.icon("situationOverdue"), "sap-icon://past");
    assert.strictEqual(formatter.icon("webhook"), "sap-icon://share-2");
  });

  QUnit.test("numbers, KPIs and quotas", function (assert) {
    assert.strictEqual(formatter.num(""), null);
    assert.strictEqual(formatter.num(5), 5);
    assert.strictEqual(formatter.kpiColor("escalatedSituations", 2), "Error");
    assert.strictEqual(formatter.kpiColor("openSituations", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("automationPercent", 60), "Good");
    assert.strictEqual(formatter.kpiColor("overdueSituations", 0), "Neutral");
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
    assert.strictEqual(formatter.hours(24), "24 h");
    assert.strictEqual(formatter.hours(720), "30 d");
    assert.strictEqual(formatter.dueText("2026-01-01T00:00:00Z", "resolved"), "", "closed: no due date");
    assert.strictEqual(formatter.dueState(true), "Error");
    assert.strictEqual(formatter.dueState(false), "None");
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
