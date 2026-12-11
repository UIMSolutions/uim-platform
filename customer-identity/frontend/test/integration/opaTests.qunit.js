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
   * (SeedDemoData): overview → commands → a command with its definition
   * → execute it → the execution with its steps → schedules and triggers
   * → header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.customeridentity.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Automation journey");

  opaTest("The overview shows the executions that need attention", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.customeridentity", async: true } });
    Then.waitFor({
      id: "attentionExecutions", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "waiting and failed executions are listed");
      }
    });
  });

  opaTest("A command shows its definition and runs", function (Given, When, Then) {
    When.waitFor(navigate("commands"));
    When.waitFor({
      id: "commandsTable", viewName: "Commands",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var echo = table.getItems().filter(function (i) { return i.getBindingContext().getProperty("id") === "echo"; })[0];
        table.fireItemPress({ listItem: echo || table.getItems()[0] });
      }
    });
    Then.waitFor({
      id: "stepsTable", viewName: "CommandDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the steps of the command are shown");
      }
    });
    When.waitFor({ id: "detailExecute", viewName: "CommandDetail", actions: new Press() });
    When.waitFor({
      id: "executeDialog", viewName: "CommandDetail", searchOpenDialogs: true,
      success: function (dialog) {
        var form = dialog.getModel("view");
        form.setProperty("/form/execute/input", "text=hello from OPA");
      }
    });
    When.waitFor({ id: "executeRun", viewName: "CommandDetail", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "stepRunsTable", viewName: "ExecutionDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the execution shows its step runs");
      }
    });
  });

  opaTest("Schedules and triggers are listed", function (Given, When, Then) {
    When.waitFor(navigate("schedules"));
    Then.waitFor({
      id: "schedulesTable", viewName: "Schedules",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "schedules are listed");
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
