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
   * (POST /api/v1/responsibility/demo-data): overview → job runs → compute.
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.responsibility.view." });

  QUnit.module("Responsibility journey");

  opaTest("The overview lists the latest job runs", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.responsibility", async: true } });
    Then.waitFor({
      id: "recentRuns", viewName: "Overview",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "job runs are listed");
      }
    });
  });

  opaTest("A run row leads to the job runs", function (Given, When, Then) {
    When.waitFor({
      id: "recentRuns", viewName: "Overview",
      success: function (table) {
        new Press().executeOn(table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "runsTable", viewName: "Workflows",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "the job runs are listed");
      }
    });
  });

  opaTest("The compute page lists the clusters", function (Given, When, Then) {
    When.waitFor({
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        nav.fireItemSelect({ item: nav.getItem().getItems()[2] });
      }
    });
    Then.waitFor({
      id: "clustersTable", viewName: "Compute",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "clusters are listed");
      }
    });
    Then.iTeardownMyUIComponent();
  });

  QUnit.start();
});
