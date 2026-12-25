/* global QUnit, opaTest */
QUnit.config.autostart = false;
sap.ui.require([
  "sap/ui/test/Opa5",
  "sap/ui/test/opaQunit",
  "sap/ui/test/actions/Press",
  "sap/ui/test/actions/EnterText"
], function (Opa5, opaQunit, Press, EnterText) {
  "use strict";

  /**
   * Journey against the real backend in open mode with demo content
   * (SeedDemoData): overview → instances → an
   * instance with its bindings and database users → the dialog of a new
   * instance → bindings → header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.postgres.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("PostgreSQL Hyperscaler Option journey");

  opaTest("The overview shows what needs attention", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.postgres", async: true } });
    Then.waitFor({
      id: "attentionBackups", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the failed backups of the demo content are listed");
      }
    });
  });

  opaTest("An instance shows its bindings and database users", function (Given, When, Then) {
    When.waitFor(navigate("instances"));
    When.waitFor({
      id: "instancesTable", viewName: "Instances",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "orders";
        })[0] || table.getItems()[0];
        table.fireItemPress({ listItem: item });
      }
    });
    ["bindings", "databaseUsers"].forEach(function (tab) {
      When.waitFor({
        id: "instanceTabs", viewName: "InstanceDetail",
        success: function (bar) { bar.fireSelect({ key: tab }); }
      });
      Then.waitFor({
        id: tab + "Table", viewName: "InstanceDetail",
        check: function (table) { return table.getItems().length > 0; },
        success: function () {
          Opa5.assert.ok(true, "the " + tab + " are listed");
        }
      });
    });
  });

  opaTest("The dialog of a new instance checks the required fields", function (Given, When, Then) {
    When.waitFor(navigate("instances"));
    When.waitFor({ id: "createInstance", viewName: "Instances", actions: new Press() });
    When.waitFor({ id: "instanceSave", viewName: "Instances", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "instanceName", viewName: "Instances", searchOpenDialogs: true,
      actions: new EnterText({ text: "OPA" }),
      success: function (input) {
        Opa5.assert.strictEqual(input.getValue(), "OPA", "the dialog stays open without the required fields");
        var dialog = input.getParent();
        while (dialog && !dialog.isA("sap.m.Dialog")) {
          dialog = dialog.getParent();
        }
        dialog.close();
      }
    });
  });

  opaTest("Bindings are listed", function (Given, When, Then) {
    When.waitFor(navigate("bindings"));
    Then.waitFor({
      id: "bindingsTable", viewName: "Bindings",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the bindings of all instances are listed");
      }
    });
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
