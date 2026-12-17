/* global QUnit */
sap.ui.define(["uim/customeridentity/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("locked"), "Error");
    assert.strictEqual(formatter.state("active"), "Success");
    assert.strictEqual(formatter.state("pending"), "Warning");
    assert.strictEqual(formatter.state("outdated"), "Warning");
    assert.strictEqual(formatter.state("suspended"), "Error");
    assert.strictEqual(formatter.state("nothing"), "None");
    assert.strictEqual(formatter.icon("customer"), "sap-icon://customer");
    assert.strictEqual(formatter.icon("loginFailed"), "sap-icon://alert");
    assert.strictEqual(formatter.customerName(" ", "ada@example.com"), "ada@example.com");
    assert.strictEqual(formatter.customerName("Ada Lovelace", "ada@example.com"), "Ada Lovelace");
  });

  QUnit.test("numbers, durations, KPIs and quotas", function (assert) {
    assert.strictEqual(formatter.num(""), null);
    assert.strictEqual(formatter.num(5), 5);
    assert.strictEqual(formatter.duration(850), "850 ms");
    assert.strictEqual(formatter.duration(200000), "3 min 20 s");
    assert.strictEqual(formatter.duration(""), "");
    assert.strictEqual(formatter.kpiColor("failedLoginsLast24h", 2), "Error");
    assert.strictEqual(formatter.kpiColor("pendingCustomers", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("loginsLast24h", 3), "Good");
    assert.strictEqual(formatter.kpiColor("customers", 0), "Neutral");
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
    assert.strictEqual(formatter.shortValue(new Array(100).join("x")).length, 80);
    assert.strictEqual(formatter.toDate(""), null);
    assert.ok(formatter.bool("true") && !formatter.bool(false));
  });
});
