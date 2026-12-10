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
   * (SeedDemoData): overview → destinations → a destination with its
   * properties and the find API → fragments → certificates → header
   * (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.destination.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Destination journey");

  opaTest("The overview shows the certificates that expire", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.destination", async: true } });
    Then.waitFor({
      id: "attentionCertificates", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "expiring and expired certificates are listed");
      }
    });
  });

  opaTest("A destination shows its properties and the find API", function (Given, When, Then) {
    When.waitFor(navigate("destinations"));
    When.waitFor({
      id: "destinationsTable", viewName: "Destinations",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("name") === "S4HANA_Sales";
        })[0] || table.getItems()[0];
        new Press().executeOn(item);
      }
    });
    Then.waitFor({
      id: "destinationHeader", viewName: "DestinationDetail",
      check: function (header) { return !!header.getTitle(); },
      success: function (header) {
        Opa5.assert.ok(true, "the destination " + header.getTitle() + " is open");
      }
    });
    When.waitFor({ id: "detailLookup", viewName: "DestinationDetail", actions: new Press() });
    Then.waitFor({
      id: "destinationTabs", viewName: "DestinationDetail",
      check: function (bar) {
        var lookup = bar.getModel("view").getProperty("/lookup");
        return bar.getSelectedKey() === "lookup" && lookup && lookup.configuration.length > 0;
      },
      success: function () {
        Opa5.assert.ok(true, "the find API returns the configuration");
      }
    });
  });

  opaTest("Fragments and certificates are listed", function (Given, When, Then) {
    When.waitFor(navigate("fragments"));
    Then.waitFor({
      id: "fragmentsTable", viewName: "Fragments",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "fragments are listed");
      }
    });
    When.waitFor(navigate("certificates"));
    Then.waitFor({
      id: "certificatesTable", viewName: "Certificates",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "certificates are listed");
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
