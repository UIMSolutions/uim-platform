/* global QUnit */
sap.ui.define(["uim/integrationsuite/model/session"], function (session) {
  "use strict";

  QUnit.module("session");

  QUnit.test("initials and languages", function (assert) {
    assert.strictEqual(session.initials("Ada Lovelace"), "AL");
    assert.strictEqual(session.initials("admin"), "AD");
    assert.strictEqual(session.normalizeLanguage("de-DE"), "de");
    assert.strictEqual(session.normalizeLanguage("fr"), "en");
    assert.deepEqual(session.ALL_SCOPES, ["Read", "Operate", "Develop", "Configure", "Admin"]);
  });

  QUnit.test("scopes drive the UI", function (assert) {
    var model = session.createSessionModel();
    var as = function (id, scopes, name) {
      session.apply(model, { mode: "jwt", loginRequired: true }, {
        token: "t", expiresAt: 1, user: { id: id, displayName: name, scopes: scopes }
      });
    };
    as("operator", ["Read", "Operate"], "Operator");
    assert.ok(model.getProperty("/canOperate"));
    assert.notOk(model.getProperty("/canDevelop") || model.getProperty("/isAdmin"));
    as("manager", ["Read", "Configure"]);
    assert.ok(model.getProperty("/canConfigure") && model.getProperty("/canDevelop") && model.getProperty("/canOperate"),
      "Configure includes Develop and Operate");
    as("viewer", ["Read"]);
    assert.notOk(model.getProperty("/canOperate"), "Read only");
    session.apply(model, { mode: "jwt", loginRequired: true, defaultTenant: "default" }, {
      token: "t", expiresAt: 1, user: { id: "admin", scopes: ["Admin"], tenant: "acme" }
    });
    assert.ok(model.getProperty("/isAdmin") && !model.getProperty("/isProvider"), "tenants only in the provider tenant");
    session.apply(model, { mode: "open", loginRequired: false, defaultTenant: "default" }, null);
    assert.ok(model.getProperty("/isAdmin") && model.getProperty("/isProvider"), "open mode: every scope");
    assert.strictEqual(model.getProperty("/user"), "anonymous");
  });
});
