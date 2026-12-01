/* global QUnit */
sap.ui.define(["uim/uiflexibility/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and layers", function (assert) {
    assert.strictEqual(formatter.state("active"), "Success");
    assert.strictEqual(formatter.state("draft"), "Information");
    assert.strictEqual(formatter.state("nope"), "None");
    assert.strictEqual(formatter.layerState("CUSTOMER"), "Indication04");
    assert.strictEqual(formatter.layerState("USER"), "Indication08");
  });

  QUnit.test("versions, lists and contents", function (assert) {
    assert.strictEqual(formatter.versionNumber(0), "—");
    assert.strictEqual(formatter.versionNumber(3), "3");
    assert.deepEqual(formatter.splitList("a, b;c"), ["a", "b", "c"]);
    assert.strictEqual(formatter.join(["Read", "Adapt"]), "Read, Adapt");
    assert.strictEqual(formatter.prettyJson("{\"a\":1}"), "{\n  \"a\": 1\n}");
    assert.strictEqual(formatter.prettyJson("no json"), "no json");
    assert.strictEqual(formatter.contentPreview(new Array(100).join("x")).length, 78);
  });

  QUnit.test("KPI colours", function (assert) {
    assert.strictEqual(formatter.kpiColor("warningsLast24h", 2), "Critical");
    assert.strictEqual(formatter.kpiColor("warningsLast24h", 0), "Neutral");
    assert.strictEqual(formatter.kpiColor("draftChanges", 1), "Good");
  });
});
