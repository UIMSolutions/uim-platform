/* global QUnit */
sap.ui.define(["uim/privatelink/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("failed"), "Error");
    assert.strictEqual(formatter.state("ready"), "Success");
    assert.strictEqual(formatter.state("pendingAcceptance"), "Warning");
    assert.strictEqual(formatter.state("revoked"), "None");
    assert.strictEqual(formatter.state("suspended"), "Error");
    assert.strictEqual(formatter.state("nothing"), "None");
    assert.strictEqual(formatter.icon("instance"), "sap-icon://chain-link");
    assert.strictEqual(formatter.icon("endpointBroken"), "sap-icon://disconnected");
  });

  QUnit.test("numbers, KPIs and quotas", function (assert) {
    assert.strictEqual(formatter.num(""), null);
    assert.strictEqual(formatter.num(5), 5);
    assert.strictEqual(formatter.kpiColor("failedInstances", 2), "Error");
    assert.strictEqual(formatter.kpiColor("pendingEndpoints", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("readyInstances", 3), "Good");
    assert.strictEqual(formatter.kpiColor("instances", 0), "Neutral");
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
    assert.strictEqual(formatter.address("10.0.0.4", "db.local", 1433), "10.0.0.4:1433", "the address wins");
    assert.strictEqual(formatter.address("", "db.local", ""), "db.local");
    assert.strictEqual(formatter.address("", "", 443), "");
    assert.strictEqual(formatter.hostPort("db.local", 5432), "db.local:5432");
    assert.strictEqual(formatter.location("aws", "eu-central-1"), "AWS · eu-central-1");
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
