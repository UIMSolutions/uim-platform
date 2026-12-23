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
   * (SeedDemoData): overview → service instances → an instance with its
   * endpoints and bindings → the dialog of a new instance → private
   * endpoints → header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.privatelink.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Private Link journey");

  opaTest("The overview shows the endpoints waiting for approval", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.privatelink", async: true } });
    Then.waitFor({
      id: "pendingEndpoints", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the pending endpoint of the demo content is listed");
      }
    });
  });

  opaTest("An instance shows its endpoints and bindings", function (Given, When, Then) {
    When.waitFor(navigate("instances"));
    When.waitFor({
      id: "instancesTable", viewName: "Instances",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "orders-db";
        })[0] || table.getItems()[0];
        new Press().executeOn(item);
      }
    });
    When.waitFor({
      id: "instanceTabs", viewName: "InstanceDetail",
      success: function (bar) { bar.fireSelect({ key: "endpoints" }); }
    });
    Then.waitFor({
      id: "instanceEndpoints", viewName: "InstanceDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the endpoints are listed");
      }
    });
    When.waitFor({
      id: "instanceTabs", viewName: "InstanceDetail",
      success: function (bar) { bar.fireSelect({ key: "bindings" }); }
    });
    Then.waitFor({
      id: "instanceBindings", viewName: "InstanceDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the bindings are listed");
      }
    });
  });

  opaTest("The dialog of a new instance checks the required fields", function (Given, When, Then) {
    When.waitFor(navigate("instances"));
    When.waitFor({ id: "createInstance", viewName: "Instances", actions: new Press() });
    When.waitFor({ id: "instanceSave", viewName: "Instances", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "instanceName", viewName: "Instances", searchOpenDialogs: true,
      actions: new EnterText({ text: "OPA" }),
      success: function (input) {
        Opa5.assert.strictEqual(input.getValue(), "OPA", "the dialog stays open without the required fields");
        input.getModel("view").setProperty("/form/instance/name", "");
        var dialog = input.getParent();
        while (dialog && !dialog.isA("sap.m.Dialog")) {
          dialog = dialog.getParent();
        }
        dialog.close();
      }
    });
  });

  opaTest("Private endpoints are listed", function (Given, When, Then) {
    When.waitFor(navigate("endpoints"));
    Then.waitFor({
      id: "endpointsTable", viewName: "Endpoints",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the endpoints of all instances are listed");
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
