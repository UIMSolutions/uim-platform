/* global QUnit */
sap.ui.define([
  "sap/ui/test/opaQunit",
  "sap/ui/test/Opa5",
  "sap/ui/test/actions/Press",
  "sap/ui/test/actions/EnterText"
], function (opaTest, Opa5, Press, EnterText) {
  "use strict";

  // Runs against a backend: opaTests.qunit.html?user=<user>&password=<password>
  // The user must not have an initial password.
  var oParameters = new URLSearchParams(window.location.search);
  var sUser = oParameters.get("user");
  var sPassword = oParameters.get("password");

  Opa5.extendConfig({ viewNamespace: "uim.kyma.view.", autoWait: true, timeout: 30 });

  function login(oPage, sName, sSecret) {
    oPage.waitFor({ id: "loginUser", viewName: "App", actions: new EnterText({ text: sName }) });
    oPage.waitFor({ id: "loginPassword", viewName: "App", actions: new EnterText({ text: sSecret }) });
    oPage.waitFor({ id: "loginButton", viewName: "App", actions: new Press() });
  }

  QUnit.module("Login", {
    before: function () { return fetch("../../api/v1/session/logout", { method: "POST" }); }
  });

  opaTest("refuses a wrong password", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.kyma" } });
    login(When, "nobody", "wrong-password");
    Then.waitFor({
      id: "loginError",
      viewName: "App",
      success: function (oStrip) { Opa5.assert.ok(oStrip.getText(), "error is shown"); }
    });
    Then.iTeardownMyUIComponent();
  });

  if (!sUser || !sPassword) {
    QUnit.skip("Main journey: needs ?user= and ?password=");
    return;
  }

  QUnit.module("Main journey");

  opaTest("logs in, shows the environments and switches to functions", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.kyma" }, hash: "environments" });
    login(When, sUser, sPassword);

    Then.waitFor({
      id: "environmentTable",
      viewName: "Main",
      success: function (oTable) {
        Opa5.assert.ok(oTable.getBinding("items"), "environment table is bound");
      }
    });

    When.waitFor({
      controlType: "sap.m.IconTabFilter",
      viewName: "Main",
      matchers: function (oFilter) { return oFilter.getKey() === "functions"; },
      actions: new Press()
    });

    Then.waitFor({
      id: "functionTable",
      viewName: "Main",
      success: function () { Opa5.assert.ok(true, "functions tab opened"); }
    });
  });

  opaTest("opens the user menu and the help", function (Given, When, Then) {
    When.waitFor({ id: "helpButton", viewName: "App", actions: new Press() });
    Then.waitFor({
      id: "helpTabs",
      viewName: "App",
      searchOpenDialogs: true,
      success: function () { Opa5.assert.ok(true, "help is open"); }
    });
    Then.iTeardownMyUIComponent();
  });
});
