/* global QUnit */
sap.ui.define(["uim/responsibility/model/session"], function (session) {
  "use strict";

  QUnit.module("session");

  QUnit.test("initials and languages", function (assert) {
    assert.strictEqual(session.initials("Ada Lovelace"), "AL");
    assert.strictEqual(session.initials("admin"), "AD");
    assert.strictEqual(session.normalizeLanguage("de-DE"), "de");
    assert.strictEqual(session.normalizeLanguage("fr"), "en");
    assert.deepEqual(session.ALL_SCOPES, ["Read", "Develop", "Operate", "Manage", "Admin"]);
  });

  QUnit.test("scopes drive the flags", function (assert) {
    var model = session.createSessionModel();
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "ada", displayName: "Ada Develop", scopes: ["Read", "Develop"] }
    });
    assert.ok(model.getProperty("/canDevelop"));
    assert.notOk(model.getProperty("/canOperate") || model.getProperty("/canManage") || model.getProperty("/isAdmin"));
    assert.strictEqual(model.getProperty("/initials"), "AD");
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "max", scopes: ["Read", "Develop", "Operate", "Manage"] }
    });
    assert.ok(model.getProperty("/canOperate") && model.getProperty("/canManage"));
    session.apply(model, { mode: "open", loginRequired: false }, null);
    assert.ok(model.getProperty("/isAdmin"), "open mode: every scope");
    assert.strictEqual(model.getProperty("/user"), "anonymous");
  });
});
