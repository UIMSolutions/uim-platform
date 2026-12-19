sap.ui.define([
  "uim/integrationsuite/controller/BaseController",
  "sap/m/MessageBox"
], function (BaseController, MessageBox) {
  "use strict";

  /**
   * The message monitor: every processed message of the tenant, newest
   * first (status, flow, correlation id, error, duration, attempt). Failed
   * messages keep their payload: retry them (a new attempt) or cancel them
   * (Operate); delete entries (Configure).
   */
  return BaseController.extend("uim.integrationsuite.controller.Monitor", {
    onInit: function () {
      this.attachPage("monitor", "navMonitor", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("messagesTable", this.eqFilters({ status: view.getProperty("/msgStatus"),
        flowId: view.getProperty("/msgFlow"), canRetry: view.getProperty("/msgRetry") === "true" ? true : "" }));
    },

    onRetryToggle: function (event) {
      this.getModel("view").setProperty("/msgRetry", event.getParameter("pressed") ? "true" : "");
      this.onFilter();
    },

    onClearFilters: function () {
      this.resetFilters({ msgStatus: "", msgFlow: "", msgRetry: "" }, this.onFilter);
    },

    onRetry: function () {
      var row = this.selectedObject("messagesTable");
      if (row) {
        this.retryMessage(row);
      }
    },

    onCancelMessage: function () {
      var row = this.selectedObject("messagesTable");
      if (!row) {
        return;
      }
      this.confirm("confirmCancel", [row.correlationId || row.id]).then(function () {
        this.invokeAction("CancelMessage", { id: row.id }).then(function () {
          this.toast("cancelled", [row.correlationId || row.id]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    /** The details of a message: correlation, route, retries and (while failed) the kept payload. */
    onMessageDetails: function (event) {
      var m = event.getParameter("listItem").getBindingContext().getObject();
      var f = this.formatter;
      var lines = [
        this.text("colFlow") + ": " + m.flowName + " (" + m.flowId + ", " + m.flowVersion + ")",
        this.text("colStatus") + ": " + f.enumText.call(this, m.status),
        this.text("colProcessed") + ": " + f.dateTime(m.processedAt),
        this.text("colSender") + ": " + (m.sender || "—") + " → " + (m.receiver || "—"),
        this.text("colCorrelationId") + ": " + (m.correlationId || "—"),
        this.text("colSize") + ": " + f.bytes(m.sizeBytes) + " · " + f.duration(m.durationMs),
        this.text("colAttempt") + ": " + m.attempt + (m.retryOf ? " (" + this.text("retryOf", [m.retryOf]) + ")" : ""),
        this.text("colChannel") + ": " + f.enumText.call(this, m.channel)
      ];
      if (m.retriedBy) {
        lines.push(this.text("retriedBy", [m.retriedBy]));
      }
      if (m.error) {
        lines.push("", m.error);
      }
      if (m.payload) {
        lines.push("", this.text("colPayload") + ":", f.prettyJson(m.payload));
      }
      MessageBox.show(lines.join("\n"), { title: this.text("messageTitle"),
        icon: m.status === "failed" ? MessageBox.Icon.ERROR : MessageBox.Icon.INFORMATION, contentWidth: "40rem" });
    },

    rowName: function (row) {
      return row.correlationId || row.id;
    }
  });
});
