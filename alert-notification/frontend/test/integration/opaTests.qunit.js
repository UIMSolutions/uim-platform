/* global QUnit, opaTest */
QUnit.config.autostart = false;
sap.ui.require([
  "sap/ui/test/Opa5",
  "sap/ui/test/opaQunit",
  "sap/ui/test/actions/Press"
], function (Opa5, opaQunit, Press) {
  "use strict";

  /**
   * Journey against the real backend in open mode with demo content
   * (POST /api/v1/alert-notification/demo-data): overview → keys of an instance →
   * instances → connectivity.
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.alertnotification.view." });

  QUnit.module("Redis journey");

  opaTest("The overview lists the instances by memory usage", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.alertnotification", async: true } });
    Then.waitFor({
      id: "runningInstances", viewName: "Overview",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "instances are listed");
      }
    });
  });

  opaTest("An instance leads to its keys", function (Given, When, Then) {
    When.waitFor({
      id: "runningInstances", viewName: "Overview",
      success: function (table) {
        var withKeys = table.getItems().filter(function (item) {
          return item.getBindingContext().getProperty("keyCount") > 0;
        });
        new Press().executeOn(withKeys[0] || table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "keysTable", viewName: "Data",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "the keys of the instance are listed");
      }
    });
  });

  opaTest("The instances page lists instances and plans", function (Given, When, Then) {
    When.waitFor({
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        nav.fireItemSelect({ item: nav.getItem().getItems()[1] });
      }
    });
    Then.waitFor({
      id: "instancesTable", viewName: "Instances",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "instances are listed");
      }
    });
  });

  opaTest("The connectivity page lists the bindings", function (Given, When, Then) {
    When.waitFor({
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        nav.fireItemSelect({ item: nav.getItem().getItems()[2] });
      }
    });
    Then.waitFor({
      id: "bindingsTable", viewName: "Connectivity",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "bindings are listed");
      }
    });
    Then.iTeardownMyUIComponent();
  });

  QUnit.start();
});
