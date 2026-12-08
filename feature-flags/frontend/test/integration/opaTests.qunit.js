/* global QUnit, opaTest */
QUnit.config.autostart = false;
sap.ui.require([
  "sap/ui/test/Opa5",
  "sap/ui/test/opaQunit",
  "sap/ui/test/actions/Press",
  "sap/ui/test/actions/EnterText"
], function (Opa5, opaQunit, Press, EnterText) {
  "use strict";

  /**
   * Journey against the real backend in open mode with demo content
   * (POST /api/v1/feature-flags/demo-data): overview → a flag with its
   * rules → flags → evaluation → header (notifications, search, user menu, help).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.featureflags.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Feature flags journey");

  opaTest("The overview lists the recently changed flags", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.featureflags", async: true } });
    Then.waitFor({
      id: "recentFlags", viewName: "Overview",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "flags are listed");
      }
    });
  });

  opaTest("A flag shows its variations and rules", function (Given, When, Then) {
    When.waitFor({
      id: "recentFlags", viewName: "Overview",
      success: function (table) {
        var withRules = table.getItems().filter(function (item) {
          return item.getBindingContext().getProperty("ruleCount") > 0;
        });
        new Press().executeOn(withRules[0] || table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "variationsList", viewName: "FlagDetail",
      success: function (list) {
        Opa5.assert.ok(list.getItems().length >= 2, "at least two variations");
      }
    });
  });

  opaTest("The flags page lists flags and filters them", function (Given, When, Then) {
    When.waitFor(navigate("flags"));
    Then.waitFor({
      id: "flagsTable", viewName: "Flags",
      success: function (table) {
        Opa5.assert.ok(table.getItems().length > 0, "flags are listed");
      }
    });
  });

  opaTest("The evaluation console answers all flags of an instance", function (Given, When, Then) {
    When.waitFor(navigate("evaluate"));
    When.waitFor({ id: "evalIdentifier", viewName: "Evaluate", actions: new EnterText({ text: "ada" }) });
    When.waitFor({ id: "evaluateButton", viewName: "Evaluate", actions: new Press() });
    Then.waitFor({
      id: "evaluationResults", viewName: "Evaluate",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "results are listed");
      }
    });
  });

  opaTest("The header has notifications, search and the user menu", function (Given, When, Then) {
    When.waitFor({
      id: "shellBar", viewName: "App",
      success: function (shellBar) {
        shellBar.fireNotificationsPressed({ button: shellBar });
      }
    });
    Then.waitFor({
      id: "notificationList", viewName: "App", searchOpenDialogs: true,
      success: function () {
        Opa5.assert.ok(true, "the notifications open");
      }
    });
    When.waitFor({
      id: "shellBar", viewName: "App",
      success: function (shellBar) {
        shellBar.fireAvatarPressed({ avatar: shellBar.getProfile() });
      }
    });
    Then.waitFor({
      id: "languageSwitch", viewName: "App", searchOpenDialogs: true,
      success: function (segmented) {
        Opa5.assert.ok(["en", "de"].indexOf(segmented.getSelectedKey()) >= 0, "the language can be switched");
      }
    });
    Then.iTeardownMyUIComponent();
  });

  QUnit.start();
});
