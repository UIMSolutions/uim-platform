/* global QUnit */
sap.ui.define(["uim/servicemanager/model/session"], function (session) {
  "use strict";

  QUnit.module("session");

  QUnit.test("initials and languages", function (assert) {
    assert.strictEqual(session.initials("Ada Lovelace"), "AL");
    assert.strictEqual(session.initials("admin"), "AD");
    assert.strictEqual(session.normalizeLanguage("de-DE"), "de");
    assert.strictEqual(session.normalizeLanguage("tr_TR"), "tr");
    assert.strictEqual(session.normalizeLanguage("it"), "en");
    assert.deepEqual(session.LANGUAGES, ["en", "de", "fr", "es", "ja", "tr"]);
    assert.deepEqual(session.ALL_SCOPES, ["Read", "Write", "Admin"]);
  });

  QUnit.test("scopes drive the UI", function (assert) {
    var model = session.createSessionModel();
    var as = function (id, scopes, name) {
      session.apply(model, { mode: "jwt", loginRequired: true }, {
        token: "t", expiresAt: 1, user: { id: id, displayName: name, scopes: scopes }
      });
    };
    as("dev", ["Read", "Write"], "Dev Eloper");
    assert.ok(model.getProperty("/canWrite"));
    assert.notOk(model.getProperty("/isAdmin"));
    as("ops", ["Read", "Admin"]);
    assert.ok(model.getProperty("/isAdmin") && !model.getProperty("/canWrite"), "Admin does not include Write");
    as("viewer", ["Read"]);
    assert.notOk(model.getProperty("/canWrite"), "Read only");
    session.apply(model, { mode: "jwt", loginRequired: true, defaultTenant: "default" }, {
      token: "t", expiresAt: 1, user: { id: "admin", scopes: ["Admin"], tenant: "acme" }
    });
    assert.ok(model.getProperty("/isAdmin") && !model.getProperty("/isProvider"), "tenants only in the provider tenant");
    session.apply(model, { mode: "open", loginRequired: false, defaultTenant: "default" }, null);
    assert.ok(model.getProperty("/isAdmin") && model.getProperty("/isProvider"), "open mode: every scope");
    assert.strictEqual(model.getProperty("/user"), "anonymous");
  });
});
