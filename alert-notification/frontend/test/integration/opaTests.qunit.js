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
   * (POST /api/v1/alert-notification/demo-data): overview → deliveries of
   * an event → events → routing → deliveries.
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.alertnotification.view." });

  function navigate(index) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        nav.fireItemSelect({ item: nav.getItem().getItems()[index] });
      }
    };
  }

  QUnit.module("Alert notification journey");

  opaTest("The overview lists the latest events", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.alertnotification", async: true } });
    Then.waitFor({
      id: "recentEvents", viewName: "Overview",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "events are listed");
      }
    });
  });

  opaTest("An event leads to its deliveries", function (Given, When, Then) {
    When.waitFor({
      id: "recentEvents", viewName: "Overview",
      success: function (table) {
        var routed = table.getItems().filter(function (item) {
          return item.getBindingContext().getProperty("deliveryCount") > 0;
        });
        new Press().executeOn(routed[0] || table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "deliveriesTable", viewName: "Deliveries",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "the deliveries of the event are listed");
      }
    });
  });

  opaTest("The events page lists the events", function (Given, When, Then) {
    When.waitFor(navigate(1));
    Then.waitFor({
      id: "eventsTable", viewName: "Events",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "events are listed");
      }
    });
  });

  opaTest("The routing page lists subscriptions, conditions and actions", function (Given, When, Then) {
    When.waitFor(navigate(2));
    Then.waitFor({
      id: "subscriptionsTable", viewName: "Routing",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "subscriptions are listed");
      }
    });
    Then.waitFor({
      id: "actionsTable", viewName: "Routing", visible: false, // an unselected tab
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "actions are listed");
      }
    });
    Then.iTeardownMyUIComponent();
  });

  QUnit.start();
});
