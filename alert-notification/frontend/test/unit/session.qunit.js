/* global QUnit */
sap.ui.define(["uim/alertnotification/model/session"], function (session) {
  "use strict";

  QUnit.module("session");

  QUnit.test("initials and languages", function (assert) {
    assert.strictEqual(session.initials("Ada Lovelace"), "AL");
    assert.strictEqual(session.initials("admin"), "AD");
    assert.strictEqual(session.normalizeLanguage("de-DE"), "de");
    assert.strictEqual(session.normalizeLanguage("fr"), "en");
    assert.deepEqual(session.ALL_SCOPES, ["Read", "Produce", "Operate", "Configure", "Admin"]);
  });

  QUnit.test("scopes drive the flags", function (assert) {
    var model = session.createSessionModel();
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "pat", displayName: "Pat Producer", scopes: ["Read", "Produce"] }
    });
    assert.ok(model.getProperty("/canProduce"));
    assert.notOk(model.getProperty("/canOperate") || model.getProperty("/canConfigure") || model.getProperty("/isAdmin"));
    assert.strictEqual(model.getProperty("/initials"), "PP");
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "olga", scopes: ["Read", "Operate"] }
    });
    assert.ok(model.getProperty("/canOperate") && model.getProperty("/canProduce"), "Operate includes Produce");
    assert.notOk(model.getProperty("/canConfigure"));
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "mia", scopes: ["Read", "Configure"] }
    });
    assert.ok(model.getProperty("/canConfigure") && model.getProperty("/canOperate") && model.getProperty("/canProduce"),
      "Configure includes Operate and Produce");
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "vic", scopes: ["Read"] }
    });
    assert.notOk(model.getProperty("/canProduce"), "Read only");
    session.apply(model, { mode: "open", loginRequired: false }, null);
    assert.ok(model.getProperty("/isAdmin"), "open mode: every scope");
    assert.strictEqual(model.getProperty("/user"), "anonymous");
  });
});
