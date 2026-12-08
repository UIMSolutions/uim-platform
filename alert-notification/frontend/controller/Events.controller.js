sap.ui.define([
  "uim/alertnotification/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox"
], function (BaseController, Filter, FilterOperator, MessageBox) {
  "use strict";

  /**
   * Events: everything the producers sent, newest first, with its routing
   * status. Send (Produce), preview the routing (Read), resend a copy
   * (Produce), delete (Configure) and the deliveries of an event.
   */
  return BaseController.extend("uim.alertnotification.controller.Events", {
    onInit: function () {
      this.attachPage("events", "navEvents", "events", function () {
        this.onEventFilter();
      });
    },

    /** Severity "critical" means error or fatal (the critical events of the overview). */
    onEventFilter: function () {
      var view = this.getModel("view");
      var severity = view.getProperty("/eventSeverity");
      var filters = this.eqFilters({
        severity: severity === "critical" ? "" : severity,
        category: view.getProperty("/eventCategory"),
        status: view.getProperty("/eventStatus")
      });
      if (severity === "critical") {
        filters.push(new Filter({ filters: [new Filter("severity", FilterOperator.EQ, "error"),
          new Filter("severity", FilterOperator.EQ, "fatal")], and: false }));
      }
      this.applyFilters("eventsTable", filters);
    },

    onClearEventFilters: function () {
      this.resetFilters({ eventSeverity: "", eventCategory: "", eventStatus: "" }, this.onEventFilter);
    },

    /** Row press or button: the deliveries of the event. */
    onShowDeliveries: function (event) {
      var row = this.pressedRow(event, "eventsTable");
      if (row) {
        this.showDeliveries("all", { deliveryEvent: row.id }, row.subject);
      }
    },

    /** All members of the selected event. */
    onEventDetails: function () {
      var e = this.selectedObject("eventsTable");
      if (!e) {
        return;
      }
      var f = this.formatter;
      var dash = function (v) { return v || "—"; };
      var lines = [
        this.text("colEventType") + ": " + e.eventType,
        this.text("colCategory") + ": " + f.enumText.call(this, e.category) + " · " + this.text("colSeverity") + ": " +
          f.enumText.call(this, e.severity),
        this.text("colEventTime") + ": " + f.dateTime(e.eventTimestamp) + " (" + this.text("colReceived") + " " +
          f.dateTime(e.createdAt) + ")",
        this.text("colResource") + ": " + dash(e.resourceName) + " · " + dash(e.resourceType) + " · " + dash(e.resourceInstance),
        this.text("colRegion") + ": " + dash(e.region),
        this.text("colTags") + ": " + dash(e.tagsText),
        "",
        e.body || "",
        "",
        this.text("colStatus") + ": " + f.enumText.call(this, e.status),
        this.text("colSubscriptions") + ": " + dash(e.subscriptionsText),
        this.text("colDeliveries") + ": " + this.text("deliveryCounts", [e.deliveredCount, e.pendingCount, e.failedCount])
      ];
      MessageBox.information(lines.join("\n"), { title: e.subject, contentWidth: "34rem" });
    },

    /** Open the Send Event dialog with a copy of the selected event (a new event; events are immutable). */
    onResend: function () {
      var e = this.selectedObject("eventsTable");
      if (!e) {
        return;
      }
      this.openDialog("event", {
        eventType: e.eventType, category: e.category, severity: e.severity, subject: e.subject, body: e.body || "",
        region: e.region || "", resourceName: e.resourceName || "", resourceType: e.resourceType || "",
        resourceInstance: e.resourceInstance || "", tags: (e.tags || []).join(", ")
      });
    }
  });
});
