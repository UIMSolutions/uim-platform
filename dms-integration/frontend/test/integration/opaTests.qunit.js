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
   * (SeedDemoData): overview → documents → a checked-out document checked in → repositories
   * → header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.dms.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Document management journey");

  opaTest("The overview shows the recently changed documents", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.dms", async: true } });
    Then.waitFor({
      id: "recentDocuments", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the documents of the demo content are listed");
      }
    });
  });

  opaTest("A checked-out document is checked in as a new version from its details", function (Given, When, Then) {
    When.waitFor(navigate("documents"));
    When.waitFor({
      id: "table", viewName: "Documents",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "spec-portal";
        })[0];
        new Press().executeOn(item);
      }
    });
    When.waitFor({ id: "detailsCheckIn", viewName: "Documents", searchOpenDialogs: true, actions: new Press() });
    When.waitFor({ id: "checkin-comment", viewName: "Documents", searchOpenDialogs: true,
      actions: new EnterText({ text: "OPA check-in" }) });
    When.waitFor({ id: "checkinSave", viewName: "Documents", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "table", viewName: "Documents",
      check: function (table) {
        return table.getItems().some(function (i) {
          var c = i.getBindingContext();
          return c.getProperty("id") === "spec-portal" && !c.getProperty("checkedOut");
        });
      },
      success: function () {
        Opa5.assert.ok(true, "the document is checked in");
      }
    });
  });

  opaTest("Repositories are listed, the failing one is marked", function (Given, When, Then) {
    When.waitFor(navigate("repositories"));
    Then.waitFor({
      id: "table", viewName: "Repositories",
      check: function (table) {
        return table.getItems().some(function (i) { return !!i.getBindingContext().getProperty("lastError"); });
      },
      success: function () {
        Opa5.assert.ok(true, "the failing repository of the demo content is marked");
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
