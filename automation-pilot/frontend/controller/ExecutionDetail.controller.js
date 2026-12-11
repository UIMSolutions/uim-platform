sap.ui.define([
  "uim/automationpilot/controller/BaseController",
  "uim/automationpilot/model/models"
], function (BaseController, models) {
  "use strict";

  /** Std time (100 ns since 0001-01-01) → ms since the epoch. */
  var EPOCH_STD = 621355968000000000;
  function stdToMs(std) {
    return std > 0 ? (std - EPOCH_STD) / 10000 : 0;
  }

  /** While an execution runs or waits, the page refreshes itself. */
  var POLL_MS = 3000;

  /**
   * One execution: progress, the runs of its steps (attempts, outputs,
   * who approved), input (secrets masked, cleared when finished) and
   * outputs, and where it came from (input set, schedule, trigger, retry).
   * Approve / reject a waiting step, cancel, retry and run again (Execute).
   */
  return BaseController.extend("uim.automationpilot.controller.ExecutionDetail", {
    onInit: function () {
      this.attachPage("execution", "executionTitle", "", function (tab, args) {
        var path = models.entityPath("Executions", args.id);
        if (this._path !== path) {
          var view = this.getModel("view");
          view.setProperty("/stepRuns", []);
          view.setProperty("/executionInput", []);
          view.setProperty("/executionOutputs", []);
        }
        this._path = path;
        this.getView().bindElement({
          path: path,
          parameters: { $select: "stepRuns,input,outputs,commandId,catalogId,commandVersion,progress,waitingStep,retryOf,note" },
          events: {
            dataReceived: function (event) {
              if (event.getParameter("error")) {
                this.showError(event.getParameter("error"));
              }
              this.updateHeader();
            }.bind(this)
          }
        });
        this.updateHeader();
      }, "executions");
      this.getRouter().attachRouteMatched(function (event) {
        if (event.getParameter("name") !== "execution") {
          this.stopPolling();
        }
      }, this);
    },

    onExit: function () {
      this.stopPolling();
    },

    updateHeader: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      context.requestObject().then(function (e) {
        if (!e) {
          return;
        }
        var view = this.getModel("view");
        view.setProperty("/pageTitle", e.commandName || e.commandId);
        view.setProperty("/stepRuns", this.stepRunsOf(e.stepRuns));
        view.setProperty("/executionInput", models.pairs(e.input));
        view.setProperty("/executionOutputs", models.pairs(e.outputs));
        if (e.status === "running" || e.status === "waiting") {
          this.startPolling();
        } else {
          this.stopPolling();
        }
      }.bind(this)).catch(function () { /* shown by dataReceived */ });
    },

    /** The JSON text of the step runs as table rows. */
    stepRunsOf: function (text) {
      return models.parseJson(text, []).map(function (r, i) {
        var output = r.output || {};
        var started = stdToMs(r.startedAt);
        var finished = stdToMs(r.finishedAt);
        var status = this.formatter.enumText.call(this, r.status);
        return {
          index: i + 1, name: r.name, kind: r.kind, status: r.status, attempts: r.attempts || 0,
          message: r.message || "",
          statusText: r.decidedBy ? status + " (" + r.decidedBy + ")" : status,
          duration: started && finished ? this.formatter.duration(finished - started) : "",
          outputText: Object.keys(output).map(function (k) { return k + " = " + output[k]; }).join("\n")
        };
      }.bind(this));
    },

    startPolling: function () {
      if (!this._poll) {
        this._poll = window.setInterval(function () {
          var binding = this.getView().getElementBinding();
          if (binding) {
            binding.refresh();
          }
        }.bind(this), POLL_MS);
      }
    },

    stopPolling: function () {
      if (this._poll) {
        window.clearInterval(this._poll);
        this._poll = null;
      }
    },

    current: function () {
      var context = this.getView().getBindingContext();
      return context ? context.getObject() : null;
    },

    onRefreshDetail: function () {
      this.getView().getElementBinding().refresh();
    },

    /** After an action the page and the lists are read again. */
    refreshAll: function () {
      this.getModel().refresh();
    },

    onOpenCommand: function () {
      var e = this.current();
      if (e) {
        this.getRouter().navTo("command", { id: e.commandId });
      }
    },

    onOpenRetried: function () {
      var e = this.current();
      if (e && e.retryOf) {
        this.getRouter().navTo("execution", { id: e.retryOf });
      }
    },

    onDecision: function (event) {
      var e = this.current();
      if (e) {
        this.openDecision(e, event.getSource().data("decision"));
      }
    },

    onCancel: function () {
      var e = this.current();
      if (e) {
        this.openCancel(e);
      }
    },

    onRetry: function () {
      var e = this.current();
      if (e) {
        this.retryExecution(e);
      }
    },

    onRunAgain: function () {
      var e = this.current();
      if (e) {
        this.openExecute(e.commandId);
      }
    },

    onDeleteExecution: function () {
      var e = this.current();
      if (!e) {
        return;
      }
      this.confirm("confirmDelete", [e.commandName + " · " + this.formatter.dateTime(e.startedAt)]).then(function () {
        this.getView().getBindingContext().delete().then(function () {
          this.toast("deleted");
          this.getRouter().navTo("executions", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
