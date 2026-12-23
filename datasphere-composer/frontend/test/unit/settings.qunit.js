/* global QUnit */
sap.ui.define(["uim/datasphere/composer/model/settings", "uim/datasphere/composer/model/notifications"], function (settings, notifications) {
  "use strict";

  QUnit.module("settings and notifications");

  QUnit.test("settings are sanitized", function (assert) {
    assert.deepEqual(settings.sanitize(null), settings.DEFAULTS);
    var s = settings.sanitize({ theme: "evil", density: "cozy", pollSeconds: "30", startPage: "runs" });
    assert.strictEqual(s.theme, "sap_fiori_3", "unknown theme → default");
    assert.strictEqual(s.pollSeconds, 30, "the select delivers text");
    assert.strictEqual(s.startPage, "runs");
    assert.strictEqual(settings.sanitize({ startPage: "builds" }).startPage, "overview", "unknown page → overview");
    assert.strictEqual(settings.densityClass("auto", true), "sapUiSizeCozy");
    assert.strictEqual(settings.densityClass("auto", false), "sapUiSizeCompact");
    assert.strictEqual(settings.densityClass("cozy", false), "sapUiSizeCozy");
  });

  QUnit.test("read state per user", function (assert) {
    var user = "qunit/" + Date.now();
    notifications.mark(user, ["a", "b"], true);
    notifications.mark(user, ["b"], false);
    assert.deepEqual(notifications.readIds(user), ["a"]);
    var items = notifications.decorate([
      { id: "a", priority: "high", createdAt: "2026-01-02T00:00:00Z" },
      { id: "b", priority: "low", createdAt: "2026-01-03T00:00:00Z" },
      { id: "c", priority: "high", createdAt: "2026-01-01T00:00:00Z" }
    ], notifications.readIds(user));
    assert.deepEqual(items.map(function (n) { return n.id; }), ["c", "b", "a"], "unread first, then by priority");
    assert.strictEqual(items[0].uiPriority, "High");
    assert.strictEqual(items[1].uiPriority, "None", "low: no icon");
    assert.strictEqual(notifications.unread(items), 2);
    notifications.prune(user, ["b"]);
    assert.deepEqual(notifications.readIds(user), [], "ids no longer delivered are forgotten");
  });
});
