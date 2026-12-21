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
   * (SeedDemoData): overview → queues → a queue, a message received and
   * acknowledged → topics → header (notifications, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.eventmesh.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  QUnit.module("Event mesh journey");

  opaTest("The overview shows the queues with open messages", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.eventmesh", async: true } });
    Then.waitFor({
      id: "fullQueues", viewName: "Overview",
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, "the queues of the demo content are listed");
      }
    });
  });

  opaTest("A message of a queue is received and acknowledged", function (Given, When, Then) {
    When.waitFor(navigate("queues"));
    When.waitFor({
      id: "table", viewName: "Queues",
      check: function (table) { return table.getItems().length > 0; },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("id") === "us-analytics";
        })[0];
        new Press().executeOn(item);
      }
    });
    When.waitFor({ id: "queueReceive", viewName: "QueueDetail", actions: new Press() });
    When.waitFor({ id: "detailsAcknowledge", viewName: "QueueDetail", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "messagesTable", viewName: "QueueDetail",
      check: function (table) {
        return table.getItems().some(function (i) { return i.getBindingContext().getProperty("status") === "acknowledged"; });
      },
      success: function () {
        Opa5.assert.ok(true, "the message is acknowledged");
      }
    });
  });

  opaTest("Topics are listed", function (Given, When, Then) {
    When.waitFor(navigate("topics"));
    Then.waitFor({
      id: "table", viewName: "Topics",
      check: function (table) { return table.getItems().length === 3; },
      success: function () {
        Opa5.assert.ok(true, "three topics");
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
