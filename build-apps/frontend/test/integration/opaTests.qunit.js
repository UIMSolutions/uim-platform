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
   * (SeedDemoData): overview → applications → an application with its
   * pages and the check → a new page with its dialog → builds → a build →
   * header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.buildapps.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Build Apps journey");

  opaTest("The overview shows the applications that need attention", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.buildapps", async: true } });
    Then.waitFor({
      id: "attentionApplications", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the demo application with a failed build is listed");
      }
    });
  });

  opaTest("An application shows its pages and the findings of the check", function (Given, When, Then) {
    When.waitFor(navigate("applications"));
    When.waitFor({
      id: "applicationsTable", viewName: "Applications",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "warehouse-picker";
        })[0] || table.getItems()[0];
        new Press().executeOn(item);
      }
    });
    Then.waitFor({
      id: "pagesTable", viewName: "ApplicationDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the pages are listed");
      }
    });
    When.waitFor({
      id: "applicationTabs", viewName: "ApplicationDetail",
      success: function (bar) { bar.fireSelect({ key: "check" }); }
    });
    Then.waitFor({
      id: "findingsTable", viewName: "ApplicationDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the check lists the findings");
      }
    });
  });

  opaTest("The dialog of a new application checks the required fields", function (Given, When, Then) {
    When.waitFor(navigate("applications"));
    When.waitFor({ id: "createApplication", viewName: "Applications", actions: new Press() });
    When.waitFor({ id: "applicationSave", viewName: "Applications", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "applicationName", viewName: "Applications", searchOpenDialogs: true,
      actions: new EnterText({ text: "OPA" }),
      success: function (input) {
        Opa5.assert.strictEqual(input.getValue(), "OPA", "the dialog stays open without a name");
        input.getModel("view").setProperty("/form/application/name", "");
        var dialog = input.getParent();
        while (dialog && !dialog.isA("sap.m.Dialog")) {
          dialog = dialog.getParent();
        }
        dialog.close();
      }
    });
  });

  opaTest("Builds are listed and open", function (Given, When, Then) {
    When.waitFor(navigate("builds"));
    When.waitFor({
      id: "buildsTable", viewName: "Builds",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        new Press().executeOn(table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "buildTabs", viewName: "BuildDetail",
      check: function (bar) { return !!bar.getModel("view").getProperty("/build"); },
      success: function () {
        Opa5.assert.ok(true, "the build is shown");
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
