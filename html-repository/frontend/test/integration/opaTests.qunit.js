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
   * versions and deployments → the dialog of a new app host → routes and
   * the route tester → header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.htmlrepository.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("HTML5 Application Repository journey");

  opaTest("The overview shows the recent deployments", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.htmlrepository", async: true } });
    Then.waitFor({
      id: "recentDeployments", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the deployments of the demo content are listed");
      }
    });
  });

  opaTest("An application shows its versions and deployments", function (Given, When, Then) {
    When.waitFor(navigate("apps"));
    When.waitFor({
      id: "appsTable", viewName: "Apps",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "orders";
        })[0] || table.getItems()[0];
        new Press().executeOn(item);
      }
    });
    Then.waitFor({
      id: "appVersions", viewName: "AppDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the versions are listed");
      }
    });
    When.waitFor({
      id: "appTabs", viewName: "AppDetail",
      success: function (bar) { bar.fireSelect({ key: "deployments" }); }
    });
    Then.waitFor({
      id: "appDeployments", viewName: "AppDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the deployment history is listed");
      }
    });
  });

  opaTest("The dialog of a new app host checks the required fields", function (Given, When, Then) {
    When.waitFor(navigate("hosts"));
    When.waitFor({ id: "createHost", viewName: "Hosts", actions: new Press() });
    When.waitFor({
      id: "hostName", viewName: "Hosts", searchOpenDialogs: true,
      success: function (input) { input.getModel("view").setProperty("/form/host/name", ""); }
    });
    When.waitFor({ id: "hostSave", viewName: "Hosts", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "hostName", viewName: "Hosts", searchOpenDialogs: true,
      actions: new EnterText({ text: "OPA" }),
      success: function (input) {
        Opa5.assert.strictEqual(input.getValue(), "OPA", "the dialog stays open without the required fields");
        input.getModel("view").setProperty("/form/host/name", "");
        var dialog = input.getParent();
        while (dialog && !dialog.isA("sap.m.Dialog")) {
          dialog = dialog.getParent();
        }
        dialog.close();
      }
    });
  });

  opaTest("Routes are listed and the route tester resolves a path", function (Given, When, Then) {
    When.waitFor(navigate("routes"));
    Then.waitFor({
      id: "routesTable", viewName: "Routes",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the routes are listed");
      }
    });
    When.waitFor({ id: "resolvePath", viewName: "Routes", actions: new EnterText({ text: "/orders/index.html" }) });
    When.waitFor({ id: "resolveButton", viewName: "Routes", actions: new Press() });
    Then.waitFor({
      id: "resolvePath", viewName: "Routes",
      check: function (input) { return !!input.getModel("view").getProperty("/resolve/result"); },
      success: function (input) {
        Opa5.assert.ok(input.getModel("view").getProperty("/resolve/result/found"), "the orders route answers");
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
