sap.ui.define([
  "uim/automationpilot/controller/BaseController",
  "uim/automationpilot/model/models"
], function (BaseController, models) {
  "use strict";

  var CHILD_TABLES = ["commandExecutionsTable", "inputSetsTable", "commandSchedulesTable", "commandTriggersTable"];

  /**
   * One command: its definition (inputs, steps, outputs, parsed from the
   * JSON texts), its executions, input sets, schedules and triggers. Run
   * (Execute), edit, copy and delete (Design); built-in commands are
   * read-only.
   */
  return BaseController.extend("uim.automationpilot.controller.CommandDetail", {
    onInit: function () {
      this.attachPage("command", "commandTitle", "definition", function (tab, args) {
        var path = models.entityPath("Commands", args.id);
        if (this._path !== path) {
          this.getModel("view").setProperty("/definition", { parameters: [], steps: [], outputs: [] });
        }
        this._path = path;
        this._id = args.id;
        this.getView().bindElement({
          path: path,
          parameters: { $select: "parameters,steps,outputs,builtIn,catalogId,timeoutSeconds,labelsText,deprecated" },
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
        CHILD_TABLES.forEach(function (id) {
          this.applyFilters(id, this.eqFilters({ commandId: args.id }));
        }.bind(this));
      }, "commands");
    },

    /** Shell title and the definition tables (from the JSON texts). */
    updateHeader: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      context.requestObject().then(function (c) {
        if (!c) {
          return;
        }
        var view = this.getModel("view");
        view.setProperty("/pageTitle", c.name);
        view.setProperty("/definition", this.definitionOf(c));
      }.bind(this)).catch(function () { /* shown by dataReceived */ });
    },

    /** The definition of a command as table rows. */
    definitionOf: function (c) {
      var parameters = models.parseJson(c.parameters, []);
      var steps = models.parseJson(c.steps, []);
      var outputs = models.parseJson(c.outputs, []);
      return {
        parameters: parameters.map(function (p) {
          return { key: p.key, type: p.type || "string", required: !!p.required,
            "default": p["default"] !== undefined ? String(p["default"]) : "", description: p.description || "" };
        }),
        steps: steps.map(function (s, i) {
          var config = s.config || {};
          return { index: i + 1, name: s.name, kind: s.kind || "echo", description: s.description || "",
            retries: s.retries || 0, onError: s.onError || "fail",
            configText: Object.keys(config).map(function (k) { return k + ": " + config[k]; }).join("\n") };
        }),
        outputs: outputs.map(function (o) { return { key: o.key, value: o.value }; })
      };
    },

    current: function () {
      var context = this.getView().getBindingContext();
      return context ? context.getObject() : null;
    },

    /** "600 s (10 min)" */
    timeoutText: function (seconds) {
      var n = this.formatter.num(seconds);
      return n ? n + " s" + (n >= 60 ? " (" + this.formatter.duration(n * 1000) + ")" : "") : "";
    },

    onDetailTab: function (event) {
      this.getRouter().navTo("command", { id: this._id, tab: event.getParameter("key") }, true);
    },

    onRefreshDetail: function () {
      this.getView().getElementBinding().refresh();
      this.refreshAll();
    },

    onOpenCatalog: function () {
      var c = this.current();
      if (c) {
        this.showCommands({ cmdCatalog: c.catalogId });
      }
    },

    onExecute: function () {
      this.openExecute(this._id);
    },

    /** Run with the selected input set. */
    onExecuteWithSet: function () {
      var set = this.selectedObject("inputSetsTable");
      if (set) {
        this.openExecute(this._id).then(function () {
          this.getModel("view").setProperty("/form/execute/inputSetId", set.id);
          this.getModel("view").setProperty("/form/execute/input", "");
        }.bind(this));
      }
    },

    onEditCommand: function () {
      this.editEntity("command", this._path);
    },

    onCopy: function () {
      var c = this.current();
      if (c) {
        this.openCopy(c);
      }
    },

    onDeleteCommand: function () {
      var c = this.current();
      if (!c) {
        return;
      }
      this.confirm("confirmDelete", [c.name]).then(function () {
        this.getView().getBindingContext().delete().then(function () {
          this.toast("deleted");
          this.getRouter().navTo("commands", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    /** Children of this command are created for it. */
    dialogPrefill: function (key) {
      return { inputSet: true, schedule: true, trigger: true }[key] ? { commandId: this._id } : {};
    },

    onOpenExecution: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("execution", { id: row.id });
    },

    onOpenSchedules: function () {
      this.getRouter().navTo("schedules", { tab: "schedules" });
    },

    onOpenTriggers: function () {
      this.getRouter().navTo("schedules", { tab: "triggers" });
    }
  });
});
