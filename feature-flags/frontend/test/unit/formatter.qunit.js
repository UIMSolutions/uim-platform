/* global QUnit */
sap.ui.define(["uim/featureflags/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("enabled"), "Success");
    assert.strictEqual(formatter.state("production"), "Error");
    assert.strictEqual(formatter.state("unknown"), "None");
    assert.strictEqual(formatter.icon("flag"), "sap-icon://flag");
    assert.strictEqual(formatter.flagStatus("enabled", true), "expired");
    assert.strictEqual(formatter.flagStatus("archived", true), "archived");
    assert.strictEqual(formatter.flagStatus("disabled", "false"), "disabled");
  });

  QUnit.test("numbers and KPIs", function (assert) {
    assert.strictEqual(formatter.num(""), null);
    assert.strictEqual(formatter.num(5), 5);
    assert.strictEqual(formatter.kpiColor("expiredFlags", 2), "Error");
    assert.strictEqual(formatter.kpiColor("unusedFlags", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("enabledFlags", 3), "Good");
    assert.strictEqual(formatter.kpiColor("flags", 0), "Neutral");
    assert.strictEqual(formatter.share(1, 4), 25);
    assert.strictEqual(formatter.share(1, 0), 0);
    assert.strictEqual(formatter.badge(0), "");
    assert.strictEqual(formatter.badge(120), "99+");
  });

  QUnit.test("rules and texts", function (assert) {
    assert.strictEqual(formatter.ruleText("identifiers", ["ada", "bob"]), "ada, bob");
    assert.strictEqual(formatter.ruleText("attribute", [], 0, "plan", "in", ["gold", "platinum"]), "plan in gold, platinum");
    assert.strictEqual(formatter.join(["a", "b"]), "a, b");
    assert.deepEqual(formatter.splitList("a, b"), ["a", "b"]);
    assert.strictEqual(formatter.prettyJson("{\"a\":1}"), "{\n  \"a\": 1\n}");
    assert.strictEqual(formatter.shortValue(new Array(100).join("x")).length, 80);
    assert.strictEqual(formatter.toDate(""), null);
  });
});
