/* global QUnit */
sap.ui.define(["uim/logistics/model/session"], function (session) {
  "use strict";

  QUnit.module("session");

  QUnit.test("initials and languages", function (assert) {
    assert.strictEqual(session.initials("Ada Lovelace"), "AL");
    assert.strictEqual(session.initials("admin"), "AD");
    assert.strictEqual(session.normalizeLanguage("de-DE"), "de");
    assert.strictEqual(session.normalizeLanguage("fr"), "en");
    assert.deepEqual(session.ALL_SCOPES, ["Read", "Execute", "Plan", "Configure", "Admin"]);
  });

  QUnit.test("scopes drive the flags", function (assert) {
    var model = session.createSessionModel();
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "olga", displayName: "Olga Operator", scopes: ["Read", "Execute"] }
    });
    assert.ok(model.getProperty("/canExecute"));
    assert.notOk(model.getProperty("/canPlan") || model.getProperty("/canConfigure") || model.getProperty("/isAdmin"));
    assert.strictEqual(model.getProperty("/initials"), "OO");
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "pia", scopes: ["Read", "Plan"] }
    });
    assert.ok(model.getProperty("/canPlan") && model.getProperty("/canExecute"), "Plan includes Execute");
    assert.notOk(model.getProperty("/canConfigure"));
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "rita", scopes: ["Read", "Configure"] }
    });
    assert.ok(model.getProperty("/canConfigure") && model.getProperty("/canPlan") && model.getProperty("/canExecute"),
      "Configure includes Plan and Execute");
    session.apply(model, { mode: "open", loginRequired: false }, null);
    assert.ok(model.getProperty("/isAdmin"), "open mode: every scope");
    assert.strictEqual(model.getProperty("/user"), "anonymous");
  });
});
