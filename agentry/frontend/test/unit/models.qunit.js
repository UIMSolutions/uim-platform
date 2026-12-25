/* global QUnit */
sap.ui.define([
  "uim/agentry/model/forms",
  "uim/agentry/model/models",
  "uim/agentry/model/notifications",
  "uim/agentry/model/resources",
  "uim/agentry/model/settings"
], function (forms, models, notifications, resources, settings) {
  "use strict";

  QUnit.module("forms");

  var FIELDS = [
    { f: "name", req: true },
    { f: "email", t: "email" },
    { f: "limit", t: "number" },
    { f: "scope", t: "select", options: ["tenant", "group"] },
    { f: "group", only: { f: "scope", v: "group" } },
    { f: "password", t: "password", req: true, optionalOnEdit: true },
    { f: "repeat", t: "password", same: "password" }
  ];

  QUnit.test("validate", function (assert) {
    var oBad = { name: " ", email: "x", limit: "1.5", scope: "group", group: "", password: "a", repeat: "b" };
    assert.deepEqual(forms.validate(FIELDS, oBad, false), {
      name: "required", email: "invalidEmail", limit: "invalidNumber", group: "required", repeat: "passwordsDiffer"
    });
    var oGood = { name: "A", email: "", limit: "3", scope: "tenant", group: "", password: "", repeat: "" };
    assert.deepEqual(forms.validate(FIELDS, oGood, true), {}, "password is optional when editing");
    assert.deepEqual(forms.validate(FIELDS, oGood, false), { password: "required" });
  });

  QUnit.test("payload", function (assert) {
    var oData = { name: " A ", email: "", limit: "3", scope: "tenant", group: "left over", password: " p ", repeat: " p " };
    assert.deepEqual(forms.payload(FIELDS, oData, null), { name: "A", limit: 3, scope: "tenant", password: " p " },
      "trimmed except passwords; hidden and repeated fields are not sent");
    assert.deepEqual(forms.payload(FIELDS, { name: "B", email: "", limit: "3", scope: "tenant", group: "", password: "", repeat: "" },
      { name: "A", email: "", limit: 3, scope: "tenant", group: "" }), { name: "B" }, "only changes");
  });

  QUnit.module("models");

  QUnit.test("initials and session", function (assert) {
    assert.strictEqual(models.initials("Ada Maria Lovelace"), "AL");
    assert.strictEqual(models.initials("admin"), "A");
    assert.strictEqual(models.initials(""), "");
    var oSession = models.sessionOf(null, { mode: "jwt" });
    assert.notOk(oSession.active);
    assert.deepEqual(oSession.scopes, []);
    assert.ok(oSession.localLogin);
  });

  QUnit.test("settings", function (assert) {
    assert.deepEqual(settings.sanitize({ theme: "evil", density: "cozy", pollSeconds: 30 }),
      { theme: "sap_fiori_3", density: "cozy", startPage: "overview", pollSeconds: "30" });
    assert.strictEqual(settings.densityClass("auto", true), "sapUiSizeCozy");
    assert.strictEqual(settings.densityClass("auto", false), "sapUiSizeCompact");
  });

  QUnit.test("notifications", function (assert) {
    var fnText = function (sKey, aArgs) { return sKey === "notif_syncFailed" ? "Sync failed: " + aArgs[0] : undefined; };
    var o = notifications.toItem({ kind: "syncFailed", subject: "Pad", detail: "x", priority: "high", targetType: "syncs" }, fnText);
    assert.strictEqual(o.title, "Sync failed: Pad");
    assert.strictEqual(o.priority, "High");
    assert.strictEqual(notifications.toItem({ kind: "new", subject: "S" }, fnText).title, "new: S", "unknown kinds are shown");
  });

  QUnit.module("resources");

  QUnit.test("authorizations", function (assert) {
    var oViewer = { scopes: ["Read"], isProvider: true, localLogin: true };
    var oAdmin = { scopes: ["Read", "Operate", "Manage", "Admin"], isProvider: false, localLogin: true };
    assert.ok(resources.canRead(resources.byKey("devices"), oViewer));
    assert.notOk(resources.canWrite(resources.byKey("devices"), oViewer));
    assert.notOk(resources.canRead(resources.byKey("users"), oViewer));
    assert.ok(resources.canRead(resources.byKey("users"), oAdmin));
    assert.notOk(resources.canRead(resources.byKey("tenants"), oAdmin), "provider tenant only");
    assert.notOk(resources.canRead(resources.byKey("users"), Object.assign({}, oAdmin, { localLogin: false })), "users of SAP BTP");
    assert.notOk(resources.canWrite(resources.byKey("audit"), oAdmin));
    assert.strictEqual(resources.byKey("constructor"), null);
  });

  // every field and action of the configuration exists in the service
  QUnit.test("configuration matches the OData metadata", function (assert) {
    return fetch(sap.ui.require.toUrl("uim/agentry/localService/metadata.xml")).then(function (r) { return r.text(); }).then(function (sXml) {
      var oXml = new DOMParser().parseFromString(sXml, "text/xml");
      var mTypes = {};
      Array.from(oXml.getElementsByTagName("EntityType")).forEach(function (t) {
        mTypes[t.getAttribute("Name")] = Array.from(t.getElementsByTagName("Property")).map(function (p) { return p.getAttribute("Name"); });
      });
      var mSets = {};
      Array.from(oXml.getElementsByTagName("EntitySet")).forEach(function (s) {
        mSets[s.getAttribute("Name")] = mTypes[s.getAttribute("EntityType").split(".").pop()];
      });
      var aActions = Array.from(oXml.getElementsByTagName("Action")).map(function (a) { return a.getAttribute("Name"); });
      var WRITE_ONLY = ["password", "adminUser", "adminPassword"];
      resources.all.forEach(function (r) {
        var aUnknown = r.columns.concat(r.fields).reduce(function (a, c) { return a.concat(c.f, c.f2 || [], c.sub || []); }, [])
          .filter(function (s) { return WRITE_ONLY.indexOf(s) < 0 && mSets[r.set].indexOf(s) < 0; });
        assert.deepEqual(aUnknown, [], r.set);
        assert.ok(r.actions.every(function (a) { return aActions.indexOf(a.name) >= 0; }), "actions of " + r.set);
      });
    });
  });
});
