/* global QUnit */
sap.ui.define(["uim/alertnotification/model/session"], function (session) {
  "use strict";

  QUnit.module("session");

  QUnit.test("initials and languages", function (assert) {
    assert.strictEqual(session.initials("Ada Lovelace"), "AL");
    assert.strictEqual(session.initials("admin"), "AD");
    assert.strictEqual(session.normalizeLanguage("de-DE"), "de");
    assert.strictEqual(session.normalizeLanguage("fr"), "en");
    assert.deepEqual(session.ALL_SCOPES, ["Read", "Operate", "Provision", "Configure", "Admin"]);
  });

  QUnit.test("scopes drive the flags", function (assert) {
    var model = session.createSessionModel();
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "dev", displayName: "Dana Developer", scopes: ["Read", "Operate"] }
    });
    assert.ok(model.getProperty("/canOperate"));
    assert.notOk(model.getProperty("/canProvision") || model.getProperty("/canConfigure") || model.getProperty("/isAdmin"));
    assert.strictEqual(model.getProperty("/initials"), "DD");
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "pia", scopes: ["Read", "Provision"] }
    });
    assert.ok(model.getProperty("/canProvision") && model.getProperty("/canOperate"), "Provision includes Operate");
    assert.notOk(model.getProperty("/canConfigure"));
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "rita", scopes: ["Read", "Configure"] }
    });
    assert.ok(model.getProperty("/canConfigure") && model.getProperty("/canProvision") && model.getProperty("/canOperate"),
      "Configure includes Provision and Operate");
    session.apply(model, { mode: "open", loginRequired: false }, null);
    assert.ok(model.getProperty("/isAdmin"), "open mode: every scope");
    assert.strictEqual(model.getProperty("/user"), "anonymous");
  });
});
