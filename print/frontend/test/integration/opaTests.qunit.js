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
   * (POST /api/v1/print/demo-data): overview → print tasks → queues.
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.print.view." });

  QUnit.module("Print journey");

  opaTest("The overview lists the latest print tasks", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.print", async: true } });
    Then.waitFor({
      id: "recentTasks", viewName: "Overview",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "print tasks are listed");
      }
    });
  });

  opaTest("A task row leads to the print monitor", function (Given, When, Then) {
    When.waitFor({
      id: "recentTasks", viewName: "Overview",
      success: function (table) {
        new Press().executeOn(table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "tasksTable", viewName: "Tasks",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "the monitor lists print tasks");
      }
    });
  });

  opaTest("The queues page lists the queues with their printers", function (Given, When, Then) {
    When.waitFor({
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        nav.fireItemSelect({ item: nav.getItem().getItems()[2] });
      }
    });
    Then.waitFor({
      id: "queuesTable", viewName: "Queues",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "queues are listed");
      }
    });
    Then.iTeardownMyUIComponent();
  });

  QUnit.start();
});
