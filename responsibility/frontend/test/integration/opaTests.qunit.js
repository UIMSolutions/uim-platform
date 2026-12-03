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
   * (POST /api/v1/responsibility/demo-data): overview → determination log → organization.
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.responsibility.view." });

  QUnit.module("Responsibility journey");

  opaTest("The overview lists the latest determinations", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.responsibility", async: true } });
    Then.waitFor({
      id: "recentDeterminations", viewName: "Overview",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "determinations are listed");
      }
    });
  });

  opaTest("A determination row leads to the determination log", function (Given, When, Then) {
    When.waitFor({
      id: "recentDeterminations", viewName: "Overview",
      success: function (table) {
        new Press().executeOn(table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "determinationsTable", viewName: "Determination",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "the determination log is listed");
      }
    });
  });

  opaTest("The organization page lists the teams", function (Given, When, Then) {
    When.waitFor({
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        nav.fireItemSelect({ item: nav.getItem().getItems()[1] });
      }
    });
    Then.waitFor({
      id: "teamsTable", viewName: "Organization",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "teams are listed");
      }
    });
    Then.iTeardownMyUIComponent();
  });

  QUnit.start();
});
