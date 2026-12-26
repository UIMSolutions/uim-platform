/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "sap/ui/test/Opa5",
  "sap/ui/test/opaQunit",
  "sap/ui/test/actions/Press",
  "sap/ui/test/actions/EnterText"
], function (Opa5, opaTest, Press, EnterText) {
  "use strict";

  /**
   * Journey against the real backend in open mode with demo content (action
   * SeedDemoData or CLI seed): overview → instances → an instance with its
   * bindings → provision dialog → catalog → administration → header.
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.servicemanager.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  function filled(id, viewName, message) {
    return {
      id: id, viewName: viewName,
      check: function (table) { return table.getItems().length > 0; },
      success: function () { Opa5.assert.ok(true, message); }
    };
  }

  QUnit.module("Service Manager journey");

  opaTest("The overview shows the key figures", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.servicemanager", async: true } });
    Then.waitFor({
      id: "kpis", viewName: "Overview",
      check: function (layout) { return layout.getContent().length > 0; },
      success: function () { Opa5.assert.ok(true, "the tiles are shown"); }
    });
  });

  opaTest("An instance shows its bindings", function (Given, When, Then) {
    When.waitFor(navigate("instances"));
    When.waitFor({
      id: "instancesTable", viewName: "Instances",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) { new Press().executeOn(table.getItems()[0]); }
    });
    When.waitFor({
      id: "instanceTabs", viewName: "InstanceDetail",
      success: function (bar) { bar.fireSelect({ key: "bindings" }); }
    });
    Then.waitFor(filled("detailBindings", "InstanceDetail", "the bindings are listed"));
  });

  opaTest("The provision dialog checks the required fields", function (Given, When, Then) {
    When.waitFor(navigate("instances"));
    When.waitFor({ id: "createInstance", viewName: "Instances", actions: new Press() });
    When.waitFor({ id: "instanceSave", viewName: "Instances", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "instanceName", viewName: "Instances", searchOpenDialogs: true,
      actions: new EnterText({ text: "OPA" }),
      success: function (input) {
        Opa5.assert.strictEqual(input.getValue(), "OPA", "the dialog stays open without a name");
      }
    });
    When.waitFor({
      id: "instanceDialog", viewName: "Instances", searchOpenDialogs: true,
      success: function (dialog) { dialog.close(); }
    });
  });

  opaTest("Catalog and administration are listed", function (Given, When, Then) {
    When.waitFor(navigate("catalog"));
    Then.waitFor(filled("offeringsTable", "Catalog", "the offerings are listed"));
    Then.waitFor(filled("plansTable", "Catalog", "the plans are listed"));
    When.waitFor(navigate("admin"));
    When.waitFor({
      id: "adminTabs", viewName: "Admin",
      success: function (bar) { bar.fireSelect({ key: "roles" }); }
    });
    Then.waitFor(filled("rolesTable", "Admin", "the built-in roles are listed"));
  });

  opaTest("The header has notifications and the user menu", function (Given, When, Then) {
    When.waitFor({
      id: "shellBar", viewName: "App",
      success: function (shellBar) { shellBar.fireNotificationsPressed({ button: shellBar }); }
    });
    Then.waitFor({
      id: "notificationList", viewName: "App", searchOpenDialogs: true,
      success: function () { Opa5.assert.ok(true, "the notifications open"); }
    });
    When.waitFor({
      id: "shellBar", viewName: "App",
      success: function (shellBar) { shellBar.fireAvatarPressed({ avatar: shellBar.getProfile() }); }
    });
    Then.waitFor({
      id: "languageSwitch", viewName: "App", searchOpenDialogs: true,
      success: function (select) {
        Opa5.assert.ok(["en", "de", "fr", "es", "ja", "tr"].indexOf(select.getSelectedKey()) >= 0, "the language can be switched");
      }
    });
    Then.iTeardownMyUIComponent();
  });

  QUnit.start();
});
