/* global QUnit */
sap.ui.define(["uim/uiflexibility/model/session"], function (session) {
  "use strict";

  QUnit.module("session");

  QUnit.test("initials and languages", function (assert) {
    assert.strictEqual(session.initials("Ada Lovelace"), "AL");
    assert.strictEqual(session.initials("admin"), "AD");
    assert.strictEqual(session.normalizeLanguage("de-DE"), "de");
    assert.strictEqual(session.normalizeLanguage("fr"), "en");
    assert.deepEqual(session.LANGUAGES, ["en", "de"]);
  });

  QUnit.test("scopes drive the flags", function (assert) {
    var model = session.createSessionModel();
    session.apply(model, { mode: "jwt", loginRequired: true }, {
      token: "t", expiresAt: 1, user: { id: "kim", displayName: "Kim Key", scopes: ["Read", "Personalize", "Adapt"] }
    });
    assert.ok(model.getProperty("/canAdapt") && model.getProperty("/canPersonalize"));
    assert.notOk(model.getProperty("/canPublish") || model.getProperty("/isAdmin"));
    assert.strictEqual(model.getProperty("/initials"), "KK");
    session.apply(model, { mode: "open", loginRequired: false }, null);
    assert.ok(model.getProperty("/isAdmin"), "open mode: every scope");
    assert.strictEqual(model.getProperty("/user"), "anonymous");
  });
});
