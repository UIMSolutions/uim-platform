/* global QUnit */
sap.ui.define([
  "sap/ui/test/opaQunit",
  "sap/ui/test/Opa5",
  "sap/ui/test/actions/Press",
  "sap/ui/test/actions/EnterText"
], function (opaTest, Opa5, Press, EnterText) {
  "use strict";

  // user and password of the backend: opaTests.qunit.html?user=admin&password=…
  var oUrl = new URLSearchParams(window.location.search);

  Opa5.extendConfig({ viewNamespace: "uim.agentry.view.", autoWait: true, timeout: 20 });

  function enter(oOpa, iField, sText) {
    oOpa.waitFor({
      controlType: "sap.m.Input",
      searchOpenDialogs: true,
      success: function (aInputs) { new EnterText({ text: sText }).executeOn(aInputs[iField]); }
    });
  }

  QUnit.module("Main journey (against a running backend)", {
    before: function () { window.sessionStorage.removeItem("uim.agentry.token"); }
  });

  opaTest("logs in and shows applications and devices", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.agentry" }, hash: "apps" });

    enter(When, 0, oUrl.get("user") || "admin");
    enter(When, 1, oUrl.get("password") || "");
    When.waitFor({
      controlType: "sap.m.Button",
      searchOpenDialogs: true,
      matchers: function (oButton) { return oButton.getType() === "Emphasized"; },
      actions: new Press()
    });

    Then.waitFor({
      id: "appsTable",
      viewName: "Resource",
      success: function (oTable) { Opa5.assert.ok(oTable.getBinding("items"), "application table is bound"); }
    });

    When.waitFor({
      controlType: "sap.tnt.NavigationListItem",
      matchers: function (oItem) { return oItem.getKey() === "devices"; },
      actions: new Press()
    });

    Then.waitFor({
      id: "devicesTable",
      viewName: "Resource",
      success: function () { Opa5.assert.ok(true, "devices opened"); }
    });

    Then.iTeardownMyUIComponent();
  });
});
