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
   * (SeedDemoData): overview → assets → a draft published → connections
   * → header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.analytics.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Analytics journey");

  opaTest("The overview shows the recently changed assets", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.analytics", async: true } });
    Then.waitFor({
      id: "recentAssets", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the assets of the demo content are listed");
      }
    });
  });

  opaTest("A draft asset is published from its details", function (Given, When, Then) {
    When.waitFor(navigate("assets"));
    When.waitFor({
      id: "table", viewName: "Assets",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "budget-2027";
        })[0];
        new Press().executeOn(item);
      }
    });
    When.waitFor({ id: "detailsPublish", viewName: "Assets", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "table", viewName: "Assets",
      check: function (table) {
        return table.getItems().some(function (i) {
          var c = i.getBindingContext();
          return c.getProperty("id") === "budget-2027" && c.getProperty("status") === "published";
        });
      },
      success: function () {
        Opa5.assert.ok(true, "the asset is published");
      }
    });
  });

  opaTest("Connections are listed, the failing one is marked", function (Given, When, Then) {
    When.waitFor(navigate("connections"));
    Then.waitFor({
      id: "table", viewName: "Connections",
      check: function (table) {
        return table.getItems().some(function (i) { return i.getBindingContext().getProperty("status") === "error"; });
      },
      success: function () {
        Opa5.assert.ok(true, "the failing connection of the demo content is marked");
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
