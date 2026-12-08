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
   * (POST /api/v1/logistics/demo-data): overview → delivery items →
   * transportation → warehouse.
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.logistics.view." });

  QUnit.module("Logistics journey");

  opaTest("The overview lists the open deliveries", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.logistics", async: true } });
    Then.waitFor({
      id: "openDeliveries", viewName: "Overview",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "open deliveries are listed");
      }
    });
  });

  opaTest("An open delivery leads to its items", function (Given, When, Then) {
    When.waitFor({
      id: "openDeliveries", viewName: "Overview",
      success: function (table) {
        new Press().executeOn(table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "itemsTable", viewName: "Deliveries",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "the items of the delivery are listed");
      }
    });
  });

  opaTest("The transportation page lists the freight orders", function (Given, When, Then) {
    When.waitFor({
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        nav.fireItemSelect({ item: nav.getItem().getItems()[1] });
      }
    });
    Then.waitFor({
      id: "freightOrdersTable", viewName: "Transportation",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "freight orders are listed");
      }
    });
  });

  opaTest("The warehouse page shows the progress of the orders", function (Given, When, Then) {
    When.waitFor({
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        nav.fireItemSelect({ item: nav.getItem().getItems()[3] });
      }
    });
    Then.waitFor({
      id: "warehouseOrdersTable", viewName: "Warehouse",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "warehouse orders are listed");
      }
    });
    Then.iTeardownMyUIComponent();
  });

  QUnit.start();
});
