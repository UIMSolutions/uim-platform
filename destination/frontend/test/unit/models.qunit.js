/* global QUnit */
sap.ui.define(["uim/destination/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("ldap.basedn=dc=example,dc=com\n\n sap-client=100 "),
      ["ldap.basedn=dc=example,dc=com", "sap-client=100"], "properties keep their commas");
    assert.strictEqual(models.number("250"), 250);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Destinations", "it's"), "/Destinations('it''s')");
  });

  QUnit.test("credentials an authentication needs", function (assert) {
    assert.ok(models.needs("user", "BasicAuthentication"));
    assert.ok(models.needs("user", "OAuth2Password") && models.needs("oauth", "OAuth2Password"));
    assert.ok(models.needs("oauth", "OAuth2ClientCredentials"));
    assert.ok(models.needs("keyStore", "ClientCertificateAuthentication"));
    assert.notOk(models.needs("user", "NoAuthentication") || models.needs("oauth", "PrincipalPropagation"));
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    ["destination", "fragment", "certificate", "import", "lookup", "user", "role", "tenant"].forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    assert.strictEqual(forms.destination.authentication, "NoAuthentication");
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/destinationTypes").map(function (i) { return i.key; }),
      ["HTTP", "RFC", "MAIL", "LDAP", "TCP"]);
    assert.strictEqual(view.getProperty("/lists/fragmentAuthentications/0/key"), "", "a fragment may keep the authentication");
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.strictEqual(models.KPIS[0][0], "destinations");
  });
});
