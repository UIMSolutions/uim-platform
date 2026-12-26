/* global QUnit */
sap.ui.define([
  "uim/kyma/model/api",
  "uim/kyma/model/catalog",
  "uim/kyma/model/models",
  "uim/kyma/model/preferences"
], function (api, catalog, models, preferences) {
  "use strict";

  QUnit.module("session");

  QUnit.test("flags follow scopes and mode", function (assert) {
    var oViewer = models.describeSession({ mode: "jwt", scopes: ["KymaViewer"], user: { id: "v", displayName: "Vera View" } });
    assert.strictEqual(oViewer.initials, "VV");
    assert.notOk(oViewer.canDevelop || oViewer.canAdmin || oViewer.canAdministrate, "a viewer only reads");

    var aScopes = ["KymaViewer", "KymaDeveloper", "KymaAdmin", "KymaUserAdmin"];
    assert.ok(models.describeSession({ mode: "jwt", scopes: aScopes }).canMaintainUsers);
    assert.notOk(models.describeSession({ mode: "xsuaa", scopes: aScopes }).canAdministrate, "with XSUAA users are maintained in BTP");
    assert.ok(models.describeSession({ mode: "xsuaa", scopes: ["KymaTenantAdmin"] }).canAdministrate);
  });

  QUnit.test("no session", function (assert) {
    var oSession = models.describeSession({ authenticated: false });
    assert.notOk(oSession.canDevelop);
    assert.strictEqual(oSession.initials, "?");
  });

  QUnit.module("preferences");

  QUnit.test("density", function (assert) {
    assert.strictEqual(preferences.densityClass("compact"), "sapUiSizeCompact");
    assert.strictEqual(preferences.densityClass("cozy"), "sapUiSizeCozy");
  });

  QUnit.module("api", {
    beforeEach: function () { this.fetch = window.fetch; },
    afterEach: function () { window.fetch = this.fetch; api.onUnauthorized(null); }
  });

  QUnit.test("errors carry status and code, 401 ends the session", function (assert) {
    var iEnded = 0;
    api.onUnauthorized(function () { iEnded += 1; });
    window.fetch = function () {
      return Promise.resolve(new Response("{\"error\":{\"code\":\"SessionEnded\",\"message\":\"gone\"}}", { status: 401 }));
    };
    return api.get("notifications").then(function () { assert.ok(false, "must fail"); }, function (oError) {
      assert.strictEqual(oError.status, 401);
      assert.strictEqual(oError.code, "SessionEnded");
      assert.strictEqual(iEnded, 1);
      return api.post("session/login", {}).catch(function () {
        assert.strictEqual(iEnded, 1, "a failed login is no ended session");
      });
    });
  });

  QUnit.test("a required CSRF token is fetched once and the request repeated", function (assert) {
    var aCalls = [];
    window.fetch = function (sUrl, mOptions) {
      aCalls.push(mOptions.method + " " + mOptions.headers["X-CSRF-Token"]);
      if (mOptions.method === "GET") {
        return Promise.resolve(new Response("{}", { status: 200, headers: { "X-CSRF-Token": "abc" } }));
      }
      return Promise.resolve(mOptions.headers["X-CSRF-Token"] === "abc"
        ? new Response("{\"ok\":true}", { status: 200 })
        : new Response("", { status: 403, headers: { "X-CSRF-Token": "Required" } }));
    };
    return api.post("notifications/read").then(function (oResult) {
      assert.ok(oResult.ok);
      assert.deepEqual(aCalls, ["POST undefined", "GET Fetch", "POST abc"]);
    });
  });

  QUnit.module("texts");

  QUnit.test("English and German have the same keys; every type has a text", function (assert) {
    var load = function (sFile) {
      return fetch(sap.ui.require.toUrl("uim/kyma/i18n/" + sFile)).then(function (r) { return r.text(); }).then(function (s) {
        return s.split("\n").filter(function (l) { return /^\w+=/.test(l); }).map(function (l) { return l.split("=")[0]; }).sort();
      });
    };
    return Promise.all([load("i18n.properties"), load("i18n_de.properties")]).then(function (a) {
      assert.deepEqual(a[1], a[0]);
      Object.keys(catalog).forEach(function (sType) {
        assert.ok(a[0].indexOf("type_" + sType) >= 0, sType);
      });
    });
  });
});
