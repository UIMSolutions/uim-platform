/* global QUnit */
sap.ui.define([
  "sap/base/util/Properties",
  "uim/agentry/model/resources",
  "uim/agentry/model/settings"
], function (Properties, resources, settings) {
  "use strict";

  var sUrl = sap.ui.require.toUrl("uim/agentry/i18n/i18n");

  QUnit.module("texts", {
    before: function () {
      this.bundles = {};
      return Promise.all(settings.LANGUAGES.map(function (sLanguage) {
        return Properties.create({ url: sUrl + (sLanguage === "en" ? "" : "_" + sLanguage) + ".properties", async: true })
          .then(function (o) { this.bundles[sLanguage] = o; }.bind(this));
      }, this));
    }
  });

  settings.LANGUAGES.slice(1).forEach(function (sLanguage) {
    QUnit.test("same keys and placeholders: " + sLanguage, function (assert) {
      var isEnum = function (k) { return k.indexOf("enum_") === 0; }; // English falls back to the formatted value
      var oEn = this.bundles.en;
      var oOther = this.bundles[sLanguage];
      var aEn = oEn.getKeys();
      var aOther = oOther.getKeys();
      assert.deepEqual(aEn.filter(function (k) { return aOther.indexOf(k) < 0; }), [], "missing");
      assert.deepEqual(aOther.filter(function (k) { return aEn.indexOf(k) < 0 && !isEnum(k); }), [], "missing in English");
      var fnArgs = function (s) { return (s.match(/\{\d\}/g) || []).sort().join(); };
      assert.deepEqual(aEn.filter(function (k) { return fnArgs(oEn.getProperty(k)) !== fnArgs(oOther.getProperty(k)); }), [], "placeholders");
    });
  });

  QUnit.test("all configured texts exist", function (assert) {
    var aKeys = [];
    resources.all.forEach(function (r) {
      aKeys.push("nav_" + r.key, "one_" + r.key, "group_" + r.group);
      aKeys.push(r.create, r.confirmDelete);
      r.columns.concat(r.fields).forEach(function (c) {
        aKeys.push(c.l);
        if (c.labels) {
          c.options.forEach(function (s) { aKeys.push(c.labels + s); });
        } else if (c.options) {
          c.options.forEach(function (s) { aKeys.push("enum_" + s); });
        }
      });
      r.actions.forEach(function (a) { aKeys.push(a.text, a.confirm); });
    });
    ["theme", "density", "startPage", "pollSeconds"].forEach(function (k) {
      var sPrefix = { theme: "theme_", density: "density_", startPage: "nav_", pollSeconds: "poll_" }[k];
      settings.OPTIONS[k].forEach(function (s) { aKeys.push(sPrefix + s); });
    });
    var aGerman = this.bundles.de.getKeys();
    assert.deepEqual(aKeys.filter(function (k) { return k && aGerman.indexOf(k) < 0; }), []);
  });
});
