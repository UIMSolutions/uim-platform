/* global QUnit */
sap.ui.define(["uim/featureflags/model/session"], function (session) {
  "use strict";

  QUnit.module("session");

  QUnit.test("initials and languages", function (assert) {
    assert.strictEqual(session.initials("Ada Lovelace"), "AL");
    assert.strictEqual(session.initials("admin"), "AD");
    assert.strictEqual(session.normalizeLanguage("de-DE"), "de");
    assert.strictEqual(session.normalizeLanguage("fr"), "en");
    assert.deepEqual(session.ALL_SCOPES, ["Read", "Evaluate", "Toggle", "Configure", "Admin"]);
  });

  QUnit.test("scopes drive the flags", function (assert) {
    var model = session.createSessionModel();
    var as = function (id, scopes, name) {
      session.apply(model, { mode: "jwt", loginRequired: true }, {
        token: "t", expiresAt: 1, user: { id: id, displayName: name, scopes: scopes }
      });
    };
    as("app", ["Read", "Evaluate"], "Checkout App");
    assert.ok(model.getProperty("/canEvaluate"));
    assert.notOk(model.getProperty("/canToggle") || model.getProperty("/canConfigure") || model.getProperty("/isAdmin"));
    assert.strictEqual(model.getProperty("/initials"), "CA");
    as("olga", ["Read", "Toggle"]);
    assert.ok(model.getProperty("/canToggle") && model.getProperty("/canEvaluate"), "Toggle includes Evaluate");
    assert.notOk(model.getProperty("/canConfigure"));
    as("mia", ["Read", "Configure"]);
    assert.ok(model.getProperty("/canConfigure") && model.getProperty("/canToggle") && model.getProperty("/canEvaluate"),
      "Configure includes Toggle and Evaluate");
    as("vic", ["Read"]);
    assert.notOk(model.getProperty("/canEvaluate"), "Read only");
    session.apply(model, { mode: "open", loginRequired: false }, null);
    assert.ok(model.getProperty("/isAdmin"), "open mode: every scope");
    assert.strictEqual(model.getProperty("/user"), "anonymous");
  });
});
