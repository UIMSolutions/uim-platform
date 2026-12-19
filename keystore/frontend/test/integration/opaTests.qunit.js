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
   * (SeedDemoData): overview → keystores → a keystore with its entries
   * and the lookup (resolution) → key entries → passwords → header
   * (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.keystore.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Keystore journey");

  opaTest("The overview shows the key entries that expire", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.keystore", async: true } });
    Then.waitFor({
      id: "attentionEntries", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "expiring and expired key entries are listed");
      }
    });
  });

  opaTest("A keystore shows its entries and the lookup", function (Given, When, Then) {
    When.waitFor(navigate("keystores"));
    When.waitFor({
      id: "keystoresTable", viewName: "Keystores",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "shop-client-acme";
        })[0] || table.getItems()[0];
        new Press().executeOn(item);
      }
    });
    Then.waitFor({
      id: "detailEntriesTable", viewName: "KeystoreDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the entries of the keystore are listed");
      }
    });
    When.waitFor({ id: "detailLookup", viewName: "KeystoreDetail", actions: new Press() });
    Then.waitFor({
      id: "keystoreTabs", viewName: "KeystoreDetail",
      check: function (bar) {
        var lookup = bar.getModel("view").getProperty("/lookup");
        return bar.getSelectedKey() === "lookup" && lookup && lookup.resolution.length > 0;
      },
      success: function () {
        Opa5.assert.ok(true, "the lookup shows the resolution");
      }
    });
  });

  opaTest("Key entries and stored passwords are listed", function (Given, When, Then) {
    When.waitFor(navigate("entries"));
    Then.waitFor({
      id: "entriesTable", viewName: "Entries",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "key entries are listed");
      }
    });
    When.waitFor(navigate("passwords"));
    Then.waitFor({
      id: "passwordsTable", viewName: "Passwords",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "stored passwords are listed");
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
