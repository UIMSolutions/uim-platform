/* global QUnit */
sap.ui.define(["uim/applicationvulnerability/model/session"], function (session) {
  "use strict";

  QUnit.module("session");

  QUnit.test("initials and languages", function (assert) {
    assert.strictEqual(session.initials("Ada Lovelace"), "AL");
    assert.strictEqual(session.initials("admin"), "AD");
    assert.strictEqual(session.normalizeLanguage("de-DE"), "de");
    assert.strictEqual(session.normalizeLanguage("fr"), "en");
    assert.deepEqual(session.ALL_SCOPES, ["Read", "Scan", "Remediate", "Configure", "Admin"]);
  });

  QUnit.test("scopes drive the UI", function (assert) {
    var model = session.createSessionModel();
    var as = function (id, scopes, name) {
      session.apply(model, { mode: "jwt", loginRequired: true }, {
        token: "t", expiresAt: 1, user: { id: id, displayName: name, scopes: scopes }
      });
    };
    as("ci", ["Read", "Scan"], "Build Pipeline");
    assert.ok(model.getProperty("/canScan"));
    assert.notOk(model.getProperty("/canRemediate") || model.getProperty("/canConfigure") || model.getProperty("/isAdmin"));
    assert.strictEqual(model.getProperty("/initials"), "BP");
    as("dev", ["Read", "Remediate"]);
    assert.ok(model.getProperty("/canRemediate") && model.getProperty("/canScan"), "Remediate includes Scan");
    assert.notOk(model.getProperty("/canConfigure"));
    as("sec", ["Read", "Configure"]);
    assert.ok(model.getProperty("/canConfigure") && model.getProperty("/canRemediate") && model.getProperty("/canScan"),
      "Configure includes Remediate and Scan");
    as("vic", ["Read"]);
    assert.notOk(model.getProperty("/canScan"), "Read only");
    session.apply(model, { mode: "open", loginRequired: false }, null);
    assert.ok(model.getProperty("/isAdmin"), "open mode: every scope");
    assert.strictEqual(model.getProperty("/user"), "anonymous");
  });
});
