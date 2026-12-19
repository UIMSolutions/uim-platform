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
   * (SeedDemoData): overview → design (flows) → a started flow → a test
   * message → the monitor → APIs, event mesh, partners → header
   * (notifications, search, user menu).
   */
  Opa5.extendConfig({ autoWait: true, timeout: 45, viewNamespace: "uim.integrationsuite.view." });

  function navigate(key) {
    return {
      id: "sideNavigation", viewName: "App",
      success: function (nav) {
        var item = nav.getItem().getItems().filter(function (i) { return i.getKey() === key; })[0];
        nav.fireItemSelect({ item: item });
      }
    };
  }

  function listed(id, viewName, what) {
    return {
      id: id, viewName: viewName,
      check: function (table) { return table.getItems().length > 0; },
      success: function () {
        Opa5.assert.ok(true, what + " are listed");
      }
    };
  }

  QUnit.module("Integration journey");

  opaTest("The overview shows the latest failed messages", function (Given, When, Then) {
    Given.iStartMyUIComponent({ componentConfig: { name: "uim.integrationsuite", async: true } });
    Then.waitFor(listed("recentFailures", "Overview", "failed messages"));
  });

  opaTest("A started flow processes a test message", function (Given, When, Then) {
    When.waitFor(navigate("design"));
    When.waitFor({
      id: "designTabs", viewName: "Design",
      success: function (tabs) { tabs.fireSelect({ key: "flows" }); }
    });
    When.waitFor({
      id: "flowsTable", viewName: "Design",
      check: function (table) {
        return table.getItems().some(function (item) {
          return item.getBindingContext().getProperty("runtimeStatus") === "started";
        });
      },
      success: function (table) {
        var item = table.getItems().filter(function (i) {
          return i.getBindingContext().getProperty("runtimeStatus") === "started";
        })[0];
        table.fireItemPress({ listItem: item });
      }
    });
    When.waitFor({ id: "detailSend", viewName: "FlowDetail", actions: new Press() });
    When.waitFor({
      id: "sendDialog", viewName: "FlowDetail", searchOpenDialogs: true,
      success: function (dialog) {
        dialog.getModel("view").setProperty("/form/send/payload", "{\"order\":\"OPA-1\"}");
        dialog.getModel("view").setProperty("/form/send/correlationId", "OPA-1");
      }
    });
    When.waitFor({ id: "sendSubmit", viewName: "FlowDetail", searchOpenDialogs: true, actions: new Press() });
    Then.waitFor({
      id: "flowMessagesTable", viewName: "FlowDetail",
      check: function (table) {
        return table.getItems().some(function (item) {
          return item.getBindingContext().getProperty("correlationId") === "OPA-1";
        });
      },
      success: function () {
        Opa5.assert.ok(true, "the test message is listed with the flow");
      }
    });
  });

  opaTest("The monitor lists messages", function (Given, When, Then) {
    When.waitFor(navigate("monitor"));
    Then.waitFor(listed("messagesTable", "Monitor", "messages"));
  });

  opaTest("APIs, the event mesh and partners are listed", function (Given, When, Then) {
    When.waitFor(navigate("apis"));
    Then.waitFor(listed("proxiesTable", "Apis", "API proxies"));
    When.waitFor(navigate("eventmesh"));
    Then.waitFor(listed("queuesTable", "EventMesh", "queues"));
    When.waitFor(navigate("partners"));
    Then.waitFor(listed("partnersTable", "Partners", "trading partners"));
  });

  opaTest("The header has notifications and the user menu", function (Given, When, Then) {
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
