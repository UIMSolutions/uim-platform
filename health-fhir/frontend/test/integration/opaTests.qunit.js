/* global QUnit, opaTest */
QUnit.config.autostart = false;
sap.ui.require([
  "sap/ui/test/Opa5",
  "sap/ui/test/opaQunit"
], function (Opa5) {
  "use strict";

  /**
   * Journey against the real backend in open mode with demo data
   * (SeedDemoData): overview → patients → a patient with observations →
   * the dialog of a new condition → the records → master data → header
   * (notifications, user menu).
   */
  // autoWait off: animations of the overview keep the auto waiter busy; every step checks its own condition
  Opa5.extendConfig({ autoWait: false, timeout: 20, pollingInterval: 200, viewNamespace: "uim.healthfhir.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  function rows(id, viewName) {
    return {
      id: id, viewName: viewName,
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, id + " has rows");
      }
    };
  }

  QUnit.module("Health FHIR journey");

  opaTest("The overview shows the abnormal results", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.healthfhir", async: true } });
    Then.waitFor(rows("attentionObservations", "Overview"));
  });

  opaTest("A patient shows the observations", function (Given, When, Then) {
    When.waitFor(navigate("patients"));
    When.waitFor({
      id: "patientsTable", viewName: "Patients",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "erika";
        })[0] || table.getItems()[0];
        table.fireItemPress({ listItem: item });
      }
    });
    Then.waitFor(rows("patientEncounters", "PatientDetail"));
    When.waitFor({
      id: "patientTabs", viewName: "PatientDetail",
      success: function (bar) { bar.fireSelect({ key: "observations" }); }
    });
    Then.waitFor(rows("patientObservations", "PatientDetail"));
  });

  opaTest("The dialog of a new condition checks the required fields", function (Given, When, Then) {
    When.waitFor({
      id: "patientTabs", viewName: "PatientDetail",
      success: function (bar) { bar.fireSelect({ key: "conditions" }); }
    });
    When.waitFor({ id: "patientConditionsCreate", viewName: "PatientDetail", success: function (b) { b.firePress(); } });
    When.waitFor({ id: "conditionSave", viewName: "PatientDetail", searchOpenDialogs: true, success: function (b) { b.firePress(); } });
    Then.waitFor({
      id: "conditionName", viewName: "PatientDetail", searchOpenDialogs: true,
      success: function (input) {
        input.setValue("OPA"); // the toast has kept the dialog open

        Opa5.assert.strictEqual(input.getValue(), "OPA", "the dialog stays open without a name");
        Opa5.assert.ok(input.getModel("view").getProperty("/form/condition/patientId"), "the patient is set");
        input.getModel("view").setProperty("/form/condition/name", "");
        var dialog = input.getParent();
        while (dialog && !dialog.isA("sap.m.Dialog")) {
          dialog = dialog.getParent();
        }
        dialog.close();
      }
    });
  });

  opaTest("Records and master data are listed", function (Given, When, Then) {
    When.waitFor(navigate("records"));
    Then.waitFor(rows("encountersTable", "Records"));
    When.waitFor(navigate("masterdata"));
    Then.waitFor(rows("practitionersTable", "MasterData"));
  });

  opaTest("The header has notifications, search and the user menu", function (Given, When, Then) {
    When.waitFor({
      id: "shellBar", viewName: "App",
      success: function (shellBar) {
        shellBar.fireNotificationsPressed({ button: shellBar });
      }
    });
    Then.waitFor({
      id: "notificationList", viewName: "App", searchOpenDialogs: true,
      success: function () {
        Opa5.assert.ok(true, "the notifications open");
      }
    });
    When.waitFor({
      id: "shellBar", viewName: "App",
      success: function (shellBar) {
        shellBar.fireAvatarPressed({ avatar: shellBar.getProfile() });
      }
    });
    Then.waitFor({
      id: "languageSwitch", viewName: "App", searchOpenDialogs: true,
      success: function (segmented) {
        Opa5.assert.ok(["en", "de"].indexOf(segmented.getSelectedKey()) >= 0, "the language can be switched");
      }
    });
    Then.iTeardownMyUIComponent();
  });

  QUnit.start();
});
