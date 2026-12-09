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
   * (SeedDemoData): overview → an application with its findings and
   * components → scan → findings → advisories → header (notifications,
   * search, user menu, help).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.applicationvulnerability.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Application vulnerability journey");

  opaTest("The overview lists the riskiest applications", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.applicationvulnerability", async: true } });
    Then.waitFor({
      id: "riskiestApps", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "applications are listed");
      }
    });
  });

  opaTest("An application shows its findings and components", function (Given, When, Then) {
    When.waitFor({
      id: "riskiestApps", viewName: "Overview",
      success: function (table) {
        new Press().executeOn(table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "appFindingsTable", viewName: "ApplicationDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the riskiest application has open findings");
      }
    });
    When.waitFor({
      id: "applicationTabs", viewName: "ApplicationDetail",
      success: function (bar) {
        bar.fireSelect({ key: "components", item: bar.getItems()[1] });
      }
    });
    Then.waitFor({
      id: "componentsTable", viewName: "ApplicationDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "components are listed");
      }
    });
  });

  opaTest("A scan of the application keeps its findings", function (Given, When, Then) {
    When.waitFor({ id: "scanButton", viewName: "ApplicationDetail", actions: new Press() });
    Then.waitFor({
      id: "appFindingsTable", viewName: "ApplicationDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the findings are still open after the scan");
      }
    });
  });

  opaTest("The findings page lists open findings of all applications", function (Given, When, Then) {
    When.waitFor(navigate("findings"));
    Then.waitFor({
      id: "findingsTable", viewName: "Findings",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "findings are listed");
      }
    });
  });

  opaTest("The advisories page lists the vulnerability database", function (Given, When, Then) {
    When.waitFor(navigate("advisories"));
    Then.waitFor({
      id: "advisoriesTable", viewName: "Advisories",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "advisories are listed");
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
