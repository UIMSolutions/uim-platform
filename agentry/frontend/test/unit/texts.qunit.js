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
      return Promise.all([Properties.create({ url: sUrl + ".properties", async: true }), Properties.create({ url: sUrl + "_de.properties", async: true })])
        .then(function (a) {
          this.en = a[0];
          this.de = a[1];
        }.bind(this));
    }
  });

  QUnit.test("English and German have the same keys and placeholders", function (assert) {
    var isEnum = function (k) { return k.indexOf("enum_") === 0; }; // English falls back to the formatted value
    var aEn = this.en.getKeys();
    var aDe = this.de.getKeys();
    assert.deepEqual(aEn.filter(function (k) { return aDe.indexOf(k) < 0; }), [], "missing in German");
    assert.deepEqual(aDe.filter(function (k) { return aEn.indexOf(k) < 0 && !isEnum(k); }), [], "missing in English");
    var fnArgs = function (s) { return (s.match(/\{\d\}/g) || []).sort().join(); };
    assert.deepEqual(aEn.filter(function (k) { return fnArgs(this.en.getProperty(k)) !== fnArgs(this.de.getProperty(k)); }, this), [], "placeholders");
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
    var aGerman = this.de.getKeys();
    assert.deepEqual(aKeys.filter(function (k) { return k && aGerman.indexOf(k) < 0; }), []);
  });
});
