sap.ui.define([
  "uim/responsibility/controller/BaseController",
  "uim/responsibility/model/models",
  "sap/m/MessageBox"
], function (BaseController, models, MessageBox) {
  "use strict";

  /**
   * Agent determination: who is responsible for a business object? A
   * simulation (Read) evaluates at any date and stores nothing; a
   * determination (Determine) is written to the determination log. The log
   * can be filtered by context and status; Admin deletes and purges it.
   */
  return BaseController.extend("uim.responsibility.controller.Determination", {
    onInit: function () {
      this.attachPage("determination", "navDetermination", "determine", function () {
        this.onLogFilter();
      });
    },

    /** The action parameters of the form, or null (toast) if the input is incomplete or no JSON object. */
    parameters: function (simulate) {
      var d = this.getModel("view").getProperty("/determination");
      if (!d.contextId && !d.objectType) {
        this.toast("contextOrType");
        return null;
      }
      var attributes;
      try {
        attributes = models.attributes(d.attributes);
      } catch (e) {
        this.toast("invalidAttributes");
        return null;
      }
      var p = { contextId: d.contextId, objectType: d.objectType, objectId: d.objectId, attributes: attributes,
        roles: models.list(d.roles).join(",") };
      if (simulate) {
        p.at = d.at;
      } else {
        p.callerApp = "fiori";
      }
      return p;
    },

    run: function (action, simulate) {
      var p = this.parameters(simulate);
      if (!p) {
        return;
      }
      var view = this.getModel("view");
      view.setProperty("/determination/result", null);
      this.invokeAction(action, p).then(function (r) {
        r.agentDetails = r.agentDetails || [];
        view.setProperty("/determination/result", r);
      }, this.showError.bind(this));
    },

    onSimulate: function () {
      this.run("SimulateDetermination", true);
    },

    onDetermine: function () {
      this.run("DetermineAgents", false);
    },

    onResetDetermination: function () {
      this.getModel("view").setProperty("/determination", models.emptyDetermination());
    },

    // ── determination log ─────────────────────────────────────────────────
    onLogFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("determinationsTable", this.eqFilters({
        contextId: view.getProperty("/logContext"),
        status: view.getProperty("/logStatus")
      }));
    },

    onClearLogFilters: function () {
      var view = this.getModel("view");
      view.setProperty("/logContext", "");
      view.setProperty("/logStatus", "");
      this.onLogFilter();
    },

    onLogDetails: function (event) {
      var item = event.getParameter("listItem");
      if (!item) {
        return;
      }
      var e = item.getBindingContext().getObject();
      var lines = [
        this.text("colTime") + ": " + this.formatter.dateTime(e.createdAt),
        this.text("colContext") + ": " + (e.contextName || e.contextId || "") + " (" + (e.objectType || "") + ")",
        this.text("colObject") + ": " + (e.objectId || "–"),
        this.text("colCaller") + ": " + (e.callerApp || "") + " · " + (e.createdBy || ""),
        this.text("colStatus") + ": " + this.formatter.enumText.call(this, e.status),
        this.text("colRule") + ": " + (e.ruleName || "–") + (e.definitionName ? " (" + e.definitionName + ")" : ""),
        this.text("colTeam") + ": " + (e.teamName || "–"),
        this.text("colEvaluatedRules") + ": " + e.evaluatedRules + " · " + this.formatter.micros(e.durationMicros),
        "",
        e.message,
        "",
        this.text("colAgents") + ":"
      ].concat((e.agentDetails || []).map(function (a) { return "• " + a; }));
      if (e.attributes) {
        lines.push("", this.text("colAttributes") + ":", this.formatter.prettyJson(e.attributes));
      }
      MessageBox.show(lines.join("\n"), { title: this.text("determinationEntry"), contentWidth: "36rem",
        icon: e.status === "success" ? MessageBox.Icon.SUCCESS : e.status === "error" ? MessageBox.Icon.ERROR
          : MessageBox.Icon.WARNING });
    },

    onPurgeDeterminations: function () {
      this.confirm("confirmPurgeDeterminations").then(function () {
        this.invokeAction("PurgeDeterminationLogs", {}).then(function (r) {
          this.toast("purged", [r.entries]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
