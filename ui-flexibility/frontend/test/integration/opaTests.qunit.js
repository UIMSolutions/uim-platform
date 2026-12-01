/* global QUnit, opaTest */
QUnit.config.autostart = false;
sap.ui.require([
  "sap/ui/test/Opa5",
  "sap/ui/test/opaQunit",
  "sap/ui/test/actions/Press",
  "sap/ui/test/matchers/AggregationLengthEquals",
  "sap/ui/test/matchers/PropertyStrictEquals"
], function (Opa5, opaQunit, Press, AggregationLengthEquals, PropertyStrictEquals) {
  "use strict";

  /**
   * Journey against the real backend in open mode with demo content
   * (POST /api/v1/flexibility/demo-data): overview → application → changes.
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.uiflexibility.view." });

  QUnit.module("Key user journey");

  opaTest("The overview lists the applications", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.uiflexibility", async: true } });
    Then.waitFor({
      id: "overviewApps", viewName: "Overview",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "applications are listed");
      }
    });
  });

  opaTest("Opening an application shows its versions", function (Given, When, Then) {
    When.waitFor({
      id: "overviewApps", viewName: "Overview",
      success: function (table) {
        new Press().executeOn(table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "versionsTable", viewName: "ApplicationDetail",
      success: function (table) {
        Opa5.assert.ok(table.getBinding("items"), "versions are bound to the application");
      }
    });
  });

  opaTest("The changes tab lists the changes in layers", function (Given, When, Then) {
    When.waitFor({
      id: "applicationTabs", viewName: "ApplicationDetail",
      success: function (bar) {
        bar.setSelectedKey("changes");
        bar.fireSelect({ key: "changes" });
      }
    });
    Then.waitFor({
      id: "changesTable", viewName: "ApplicationDetail",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "changes are listed");
      }
    });
    Then.iTeardownMyUIComponent();
  });

  QUnit.start();
});
