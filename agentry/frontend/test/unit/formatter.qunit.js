/* global QUnit */
sap.ui.define([
  "uim/agentry/model/formatter",
  "sap/ui/core/library"
], function (formatter, coreLibrary) {
  "use strict";

  var ValueState = coreLibrary.ValueState;

  QUnit.module("formatter");

  QUnit.test("statusState", function (assert) {
    assert.strictEqual(formatter.statusState("published"), ValueState.Success);
    assert.strictEqual(formatter.statusState("inProgress"), ValueState.Warning);
    assert.strictEqual(formatter.statusState("rolledBack"), ValueState.Error);
    assert.strictEqual(formatter.statusState("x"), ValueState.None);
  });

  QUnit.test("enumText", function (assert) {
    assert.strictEqual(formatter.enumText("inProgress"), "In Progress");
    assert.strictEqual(formatter.enumText("rolledBack"), "Rolled Back");
    assert.strictEqual(formatter.enumText(null), "");
  });

  QUnit.test("bytes / sum / bytesSum (Edm.Int64 as string)", function (assert) {
    assert.strictEqual(formatter.bytes("512"), "512 B");
    assert.strictEqual(formatter.bytes(1536), "1.5 KiB");
    assert.strictEqual(formatter.sum("2", 3), 5);
    assert.strictEqual(formatter.bytesSum("1048576", "1048576"), "2.0 MiB");
    assert.strictEqual(formatter.bytes("2,048"), "2.0 KiB");
    assert.strictEqual(formatter.platformText("ios"), "iOS");
  });

  QUnit.test("badge, join and relativeTime", function (assert) {
    assert.strictEqual(formatter.badge(0), "");
    assert.strictEqual(formatter.badge(7), "7");
    assert.strictEqual(formatter.badge(120), "99+");
    assert.strictEqual(formatter.join(["a", "b"]), "a, b");
    assert.strictEqual(formatter.join(null), "");
    assert.strictEqual(formatter.relativeTime(""), "");
    document.documentElement.lang = "en";
    assert.strictEqual(formatter.relativeTime(new Date(Date.now() - 2 * 3600 * 1000 - 5000).toISOString()), "2 hours ago");
  });
});
