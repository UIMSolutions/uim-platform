/* global QUnit */
sap.ui.define(["uim/buildapps/model/session"], function (session) {
  "use strict";

  QUnit.module("session");

  QUnit.test("initials and languages", function (assert) {
    assert.strictEqual(session.initials("Ada Lovelace"), "AL");
    assert.strictEqual(session.initials("admin"), "AD");
    assert.strictEqual(session.normalizeLanguage("de-DE"), "de");
    assert.strictEqual(session.normalizeLanguage("fr"), "en");
    assert.deepEqual(session.ALL_SCOPES, ["Read", "Build", "Design", "Admin"]);
  });

  QUnit.test("scopes drive the UI", function (assert) {
    var model = session.createSessionModel();
    var as = function (id, scopes, name) {
      session.apply(model, { mode: "jwt", loginRequired: true }, {
        token: "t", expiresAt: 1, user: { id: id, displayName: name, scopes: scopes }
      });
    };
    as("tom", ["Read", "Build"], "Tom Tester");
    assert.ok(model.getProperty("/canBuild"));
    assert.notOk(model.getProperty("/canDesign") || model.getProperty("/isAdmin"));
    as("dana", ["Read", "Design"]);
    assert.ok(model.getProperty("/canDesign") && model.getProperty("/canBuild"), "Design includes Build");
    as("viewer", ["Read"]);
    assert.notOk(model.getProperty("/canBuild"), "Read only");
    session.apply(model, { mode: "jwt", loginRequired: true, defaultTenant: "default" }, {
      token: "t", expiresAt: 1, user: { id: "admin", scopes: ["Admin"], tenant: "acme" }
    });
    assert.ok(model.getProperty("/isAdmin") && !model.getProperty("/isProvider"), "tenants only in the provider tenant");
    session.apply(model, { mode: "open", loginRequired: false, defaultTenant: "default" }, null);
    assert.ok(model.getProperty("/isAdmin") && model.getProperty("/isProvider"), "open mode: every scope");
    assert.strictEqual(model.getProperty("/user"), "anonymous");
  });
});
