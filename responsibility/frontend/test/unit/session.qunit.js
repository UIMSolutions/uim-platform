/* global QUnit */
sap.ui.define(["uim/responsibility/model/session"], function (session) {
  "use strict";

  QUnit.module("session");

  QUnit.test("initials and languages", function (assert) {
    assert.strictEqual(session.initials("Ada Lovelace"), "AL");
    assert.strictEqual(session.initials("admin"), "AD");
    assert.strictEqual(session.normalizeLanguage("de-DE"), "de");
    assert.strictEqual(session.normalizeLanguage("fr"), "en");
    assert.deepEqual(session.ALL_SCOPES, ["Read", "Determine", "Maintain", "Configure", "Admin"]);
  });

  QUnit.test("scopes drive the flags", function (assert) {
    var model = session.createSessionModel();
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "tom", displayName: "Tom Maintain", scopes: ["Read", "Maintain"] }
    });
    assert.ok(model.getProperty("/canMaintain"));
    assert.notOk(model.getProperty("/canConfigure") || model.getProperty("/canDetermine") || model.getProperty("/isAdmin"));
    assert.strictEqual(model.getProperty("/initials"), "TM");
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "rita", scopes: ["Read", "Configure"] }
    });
    assert.ok(model.getProperty("/canConfigure") && model.getProperty("/canMaintain"), "Configure includes Maintain");
    session.apply(model, { mode: "open", loginRequired: false }, null);
    assert.ok(model.getProperty("/isAdmin"), "open mode: every scope");
    assert.strictEqual(model.getProperty("/user"), "anonymous");
  });
});
