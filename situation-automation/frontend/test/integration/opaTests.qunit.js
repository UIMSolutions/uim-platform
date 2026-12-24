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
   * (SeedDemoData): overview → situation templates → a template with its
   * situations and rules → the dialog of a new template → situations →
   * header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.situationautomation.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Situation Automation journey");

  opaTest("The overview shows the situations that need attention", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.situationautomation", async: true } });
    Then.waitFor({
      id: "attentionSituations", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the escalated and critical situations of the demo content are listed");
      }
    });
  });

  opaTest("A template shows its situations and rules", function (Given, When, Then) {
    When.waitFor(navigate("templates"));
    When.waitFor({
      id: "templatesTable", viewName: "Templates",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "late-delivery";
        })[0] || table.getItems()[0];
        table.fireItemPress({ listItem: item });
      }
    });
    When.waitFor({
      id: "templateTabs", viewName: "TemplateDetail",
      success: function (bar) { bar.fireSelect({ key: "situations" }); }
    });
    Then.waitFor({
      id: "templateSituations", viewName: "TemplateDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the situations are listed");
      }
    });
    When.waitFor({
      id: "templateTabs", viewName: "TemplateDetail",
      success: function (bar) { bar.fireSelect({ key: "rules" }); }
    });
    Then.waitFor({
      id: "templateRules", viewName: "TemplateDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the rules are listed");
      }
    });
  });

  opaTest("The dialog of a new template checks the required fields", function (Given, When, Then) {
    When.waitFor(navigate("templates"));
    When.waitFor({ id: "createTemplate", viewName: "Templates", actions: new Press() });
    When.waitFor({ id: "templateSave", viewName: "Templates", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "templateName", viewName: "Templates", searchOpenDialogs: true,
      actions: new EnterText({ text: "OPA" }),
      success: function (input) {
        Opa5.assert.strictEqual(input.getValue(), "OPA", "the dialog stays open without the required fields");
        input.getModel("view").setProperty("/form/template/name", "");
        var dialog = input.getParent();
        while (dialog && !dialog.isA("sap.m.Dialog")) {
          dialog = dialog.getParent();
        }
        dialog.close();
      }
    });
  });

  opaTest("Situations are listed", function (Given, When, Then) {
    When.waitFor(navigate("situations"));
    Then.waitFor({
      id: "situationsTable", viewName: "Situations",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the situations of all templates are listed");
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
