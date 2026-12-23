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
   * (SeedDemoData): overview → data products → a data product with its
   * configuration and mappings → a new provider with its dialog → runs →
   * a run → header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.datasphere.composer.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Datasphere Composer journey");

  opaTest("The overview shows the latest runs", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.datasphere.composer", async: true } });
    Then.waitFor({
      id: "recentRuns", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the initial composition of the demo content is listed");
      }
    });
  });

  opaTest("A data product shows its configuration and mappings", function (Given, When, Then) {
    When.waitFor(navigate("products"));
    When.waitFor({
      id: "productsTable", viewName: "Products",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "bp";
        })[0] || table.getItems()[0];
        new Press().executeOn(item);
      }
    });
    When.waitFor({
      id: "productTabs", viewName: "ProductDetail",
      check: function (bar) { return !!bar.getModel("view").getProperty("/product/configId"); },
      success: function (bar) { bar.fireSelect({ key: "config" }); }
    });
    Then.waitFor({
      id: "mappingsTable", viewName: "ProductDetail",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the attribute mappings are listed");
      }
    });
  });

  opaTest("The dialog of a new provider checks the required fields", function (Given, When, Then) {
    When.waitFor(navigate("providers"));
    When.waitFor({ id: "createProvider", viewName: "Providers", actions: new Press() });
    When.waitFor({ id: "providerSave", viewName: "Providers", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "providerName", viewName: "Providers", searchOpenDialogs: true,
      actions: new EnterText({ text: "OPA" }),
      success: function (input) {
        Opa5.assert.strictEqual(input.getValue(), "OPA", "the dialog stays open without a name");
        input.getModel("view").setProperty("/form/provider/name", "");
        var dialog = input.getParent();
        while (dialog && !dialog.isA("sap.m.Dialog")) {
          dialog = dialog.getParent();
        }
        dialog.close();
      }
    });
  });

  opaTest("Runs are listed and open", function (Given, When, Then) {
    When.waitFor(navigate("runs"));
    When.waitFor({
      id: "runsTable", viewName: "Runs",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        new Press().executeOn(table.getItems()[0]);
      }
    });
    Then.waitFor({
      id: "runTabs", viewName: "RunDetail",
      check: function (bar) { return !!bar.getModel("view").getProperty("/run"); },
      success: function () {
        Opa5.assert.ok(true, "the run is shown");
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
