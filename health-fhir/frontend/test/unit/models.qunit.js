/* global QUnit */
sap.ui.define(["uim/healthfhir/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("a=1,2\n\n b=3 "), ["a=1,2", "b=3"], "lines keep their commas");
    assert.strictEqual(models.number("250"), 250);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Patients", "it's"), "/Patients('it''s')");
  });

  QUnit.test("FHIR dates of new records", function (assert) {
    var d = new Date(2026, 0, 5, 7, 8, 9);
    assert.strictEqual(models.today(d), "2026-01-05");
    assert.ok(/^2026-01-05T07:08:09[+-]\d{2}:\d{2}$/.test(models.now(d)), "dateTime with offset: " + models.now(d));
  });

  QUnit.test("filters of the tables", function (assert) {
    Object.keys(models.TABLE_FILTERS).forEach(function (table) {
      var def = models.TABLE_FILTERS[table];
      Object.keys(def.values).forEach(function (property) {
        assert.ok(models.FILTERS[property], table + ": " + property + " has a value list");
      });
      if (def.flag) {
        assert.ok(models.FLAGS[def.flag], table + ": toggle " + def.flag);
      }
    });
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    ["patient", "practitioner", "organization", "medication", "encounter", "condition", "observation", "prescription",
      "user", "role", "tenant"].forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    assert.strictEqual(forms.patient.generalPractitionerId, "", "references are kept as id …");
    assert.strictEqual(forms.patient.generalPractitionerName, "", "… and name");
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/priority").map(function (i) { return i.key; }), ["routine", "urgent", "asap", "stat"]);
    assert.strictEqual(view.getProperty("/lists/genderOptional")[0].key, "", "optional lists start empty");
    assert.strictEqual(view.getProperty("/filterLists/encStatus")[0].key, "", "filters start with all");
    assert.strictEqual(view.getProperty("/obsAbnormal"), false);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
  });
});
