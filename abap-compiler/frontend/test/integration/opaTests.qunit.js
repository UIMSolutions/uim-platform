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
   * (SeedDemoData): overview → programs → a program with its source,
   * compiled on the page (diagnostics) → compilation jobs → a job →
   * header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.abap.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("ABAP compiler journey");

  opaTest("The overview shows the programs that need attention", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.abap", async: true } });
    Then.waitFor({
      id: "attentionPrograms", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the demo program with syntax errors is listed");
      }
    });
  });

  opaTest("A program opens in the editor and compiles with diagnostics", function (Given, When, Then) {
    When.waitFor(navigate("programs"));
    When.waitFor({
      id: "programsTable", viewName: "Programs",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "broken-demo";
        })[0] || table.getItems()[0];
        new Press().executeOn(item);
      }
    });
    Then.waitFor({
      id: "sourceEditor", viewName: "ProgramDetail",
      check: function (editor) { return editor.getValue().indexOf("REPORT") >= 0; },
      success: function () {
        Opa5.assert.ok(true, "the source is in the editor");
      }
    });
    When.waitFor({ id: "detailCheck", viewName: "ProgramDetail", actions: new Press() });
    Then.waitFor({
      id: "diagnosticsTable", viewName: "ProgramDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the syntax check lists the diagnostics");
      }
    });
  });

  opaTest("Compilation jobs are listed and open", function (Given, When, Then) {
    When.waitFor(navigate("jobs"));
    When.waitFor({
      id: "jobsTable", viewName: "Jobs",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        new Press().executeOn(table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "jobTabs", viewName: "JobDetail",
      check: function (bar) { return !!bar.getModel("view").getProperty("/job"); },
      success: function () {
        Opa5.assert.ok(true, "the job is shown");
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
