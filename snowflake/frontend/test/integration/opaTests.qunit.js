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
   * (SeedDemoData): overview → accounts → an
   * account with its warehouses and shares → the dialog of a new account →
   * warehouses →
   * header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.snowflake.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Snowflake Connect journey");

  opaTest("The overview shows what needs attention", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.snowflake", async: true } });
    Then.waitFor({
      id: "attentionShares", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the failed and waiting shares of the demo content are listed");
      }
    });
  });

  opaTest("An account shows its warehouses and shares", function (Given, When, Then) {
    When.waitFor(navigate("accounts"));
    When.waitFor({
      id: "accountsTable", viewName: "Accounts",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "analytics";
        })[0] || table.getItems()[0];
        table.fireItemPress({ listItem: item });
      }
    });
    ["warehouses", "shares"].forEach(function (tab) {
      When.waitFor({
        id: "accountTabs", viewName: "AccountDetail",
        success: function (bar) { bar.fireSelect({ key: tab }); }
      });
      Then.waitFor({
        id: tab + "Table", viewName: "AccountDetail",
        check: function (table) { return table.getItems().length > 0; },
        success: function () {
          Opa5.assert.ok(true, "the " + tab + " are listed");
        }
      });
    });
  });

  opaTest("The dialog of a new account checks the required fields", function (Given, When, Then) {
    When.waitFor(navigate("accounts"));
    When.waitFor({ id: "createAccount", viewName: "Accounts", actions: new Press() });
    When.waitFor({ id: "accountSave", viewName: "Accounts", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "accountName", viewName: "Accounts", searchOpenDialogs: true,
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

  opaTest("Warehouses are listed", function (Given, When, Then) {
    When.waitFor(navigate("warehouses"));
    Then.waitFor({
      id: "warehousesTable", viewName: "Warehouses",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the warehouses of all accounts are listed");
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
