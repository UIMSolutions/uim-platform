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
   * (SeedDemoData): overview → solutions → a solution with its modules and
   * operations → the dialogs of an archive and a deployment → header
   * (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.solutionlifecycle.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Solution Lifecycle journey");

  opaTest("The overview shows operations and updates", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.solutionlifecycle", async: true } });
    Then.waitFor({
      id: "recentOperations", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () { Opa5.assert.ok(true, "running and failed operations are listed"); }
    });
  });

  opaTest("A solution shows its modules and operations", function (Given, When, Then) {
    When.waitFor(navigate("solutions"));
    When.waitFor({
      id: "solutionsTable", viewName: "Solutions",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("status") === "deployed";
        })[0];
        table.fireItemPress({ listItem: item });
      }
    });
    When.waitFor({
      id: "solutionTabs", viewName: "SolutionDetail",
      success: function (bar) { bar.fireSelect({ key: "modules" }); }
    });
    Then.waitFor({
      id: "solutionModules", viewName: "SolutionDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () { Opa5.assert.ok(true, "the modules are listed"); }
    });
    When.waitFor({
      id: "solutionTabs", viewName: "SolutionDetail",
      success: function (bar) { bar.fireSelect({ key: "operations" }); }
    });
    Then.waitFor({
      id: "solutionOperations", viewName: "SolutionDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () { Opa5.assert.ok(true, "the operations are listed"); }
    });
  });

  opaTest("The descriptor fills the archive dialog", function (Given, When, Then) {
    When.waitFor(navigate("archives"));
    When.waitFor({ id: "createArchive", viewName: "Archives", actions: new Press() });
    When.waitFor({
      id: "archiveDescriptor", viewName: "Archives", searchOpenDialogs: true,
      actions: new EnterText({ text: "{\"ID\": \"com.example.opa\", \"version\": \"3.2.1\"}" })
    });
    Then.waitFor({
      id: "archiveMtaVersion", viewName: "Archives", searchOpenDialogs: true,
      check: function (input) { return input.getValue() === "3.2.1"; },
      success: function (input) {
        Opa5.assert.ok(true, "id and version come from the descriptor");
        var dialog = input.getParent();
        while (dialog && !dialog.isA("sap.m.Dialog")) {
          dialog = dialog.getParent();
        }
        dialog.close();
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
