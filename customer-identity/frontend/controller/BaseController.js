sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/customeridentity/model/formatter",
  "uim/customeridentity/model/models",
  "uim/customeridentity/model/session",
  "uim/customeridentity/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit,
   * delete, unbound OData actions, running commands, approvals, export /
   * import of catalogs and table filters. The
   * header (search, notifications, help, user menu) is in the App controller.
   */
  return Controller.extend("uim.customeridentity.controller.BaseController", {
    formatter: formatter,

    getRouter: function () {
      return UIComponent.getRouterFor(this);
    },

    getModel: function (name) {
      return this.getView().getModel(name) || this.getOwnerComponent().getModel(name);
    },

    text: function (key, args) {
      return this.getOwnerComponent().getModel("i18n").getResourceBundle().getText(key, args);
    },

    /** Binding formatter: an i18n pattern with the other parts as {0}, {1} … ("{0} connections"). */
    formatText: function (pattern) {
      var args = Array.prototype.slice.call(arguments, 1).map(function (v) {
        return v === undefined || v === null ? "" : v;
      });
      return pattern ? formatMessage(pattern, args) : "";
    },

    /** Texts of enumeration values in bindings ("inProgress" → "In progress"). */
    enumText: function (value) {
      return formatter.enumText.call(this, value);
    },

    /** "Restart application (Cloud Foundry Operations)" in the selects of commands. */
    nameWithParent: function (name, parent) {
      return parent ? name + " (" + parent + ")" : name;
    },

    /** Authentication mode: "Built-in login (JWT)" */
    modeText: function (mode) {
      return mode ? this.text("mode_" + mode) : "";
    },

    /** "5 minutes ago", or "Never". */
    lastText: function (time) {
      return time ? formatter.relativeTime(time) : this.text("never");
    },

    /** "ada, 5 minutes ago" */
    changedText: function (user, time) {
      var when = formatter.relativeTime(time);
      return user ? user + (when ? ", " + when : "") : when;
    },

    toast: function (key, args) {
      MessageToast.show(this.text(key, args));
    },

    token: function () {
      return this.getModel("session").getProperty("/token");
    },

    /** Root of the REST API (search, notifications): "/api/v1/customer-identity". */
    apiRoot: function () {
      return "/api/v1/customer-identity";
    },

    serviceUrl: function () {
      return this.getOwnerComponent().getManifestEntry("/sap.app/dataSources/mainService").uri;
    },

    /** Show the backend error (already in the UI language); an expired session (401) leads back to the login. */
    showError: function (error) {
      if (error && error.status === 401 && this.getModel("session").getProperty("/loginRequired")) {
        MessageBox.warning(this.text("sessionExpired"), {
          onClose: function () { this.getOwnerComponent().logout(); }.bind(this)
        });
        return;
      }
      MessageBox.error((error && error.message) || this.text("unknownError"));
    },

    // ── page / navigation ──────────────────────────────────────────────────
    /** Register a route: sets the shell title, the selected tab and the navigation item. */
    attachPage: function (route, titleKey, defaultTab, onMatched, navKey) {
      this.getRouter().getRoute(route).attachPatternMatched(function (event) {
        var args = event.getParameter("arguments") || {};
        var tab = args.tab || defaultTab;
        var view = this.getModel("view");
        view.setProperty("/page", route);
        view.setProperty("/navKey", navKey || route);
        view.setProperty("/pageTitle", this.text(titleKey));
        view.setProperty("/tab", tab);
        if (onMatched) {
          onMatched.call(this, tab, args);
        }
      }, this);
    },

    /** IconTabBar selection → URL (keeps the browser history clean). */
    onTabSelect: function (event) {
      var view = this.getModel("view");
      this.getRouter().navTo(view.getProperty("/page"), { tab: event.getParameter("key") }, true);
    },

    onNavBack: function () {
      if (History.getInstance().getPreviousHash() !== undefined) {
        window.history.go(-1);
      } else {
        this.getRouter().navTo("overview", {}, true);
      }
    },

    onHome: function () {
      this.getRouter().navTo("overview");
    },

    // ── helpers ────────────────────────────────────────────────────────────
    /** Re-read everything that is bound to the OData model. */
    refreshAll: function () {
      this.getModel().refresh();
    },

    onRefresh: function () {
      this.refreshAll();
    },

    setBusy: function (busy) {
      this.getModel("view").setProperty("/busy", busy);
    },

    /** OK/Cancel confirmation; resolves only on OK. */
    confirm: function (key, args) {
      return new Promise(function (resolve) {
        MessageBox.confirm(this.text(key, args), {
          onClose: function (action) {
            if (action === MessageBox.Action.OK) {
              resolve();
            }
          }
        });
      }.bind(this));
    },

    /** Invoke an unbound OData action and refresh on success; resolves with the result. */
    invokeAction: function (name, parameters) {
      var operation = this.getModel().bindContext("/" + name + "(...)");
      Object.keys(parameters || {}).forEach(function (key) {
        if (parameters[key] !== "" && parameters[key] !== undefined && parameters[key] !== null) {
          operation.setParameter(key, parameters[key]);
        }
      });
      this.setBusy(true);
      return operation.execute().then(function () {
        this.refreshAll();
        return operation.getBoundContext().getObject();
      }.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    /** Apply filters to the items of a (possibly suspended) table and resume it. */
    applyFilters: function (tableId, filters) {
      var binding = this.byId(tableId).getBinding("items");
      binding.filter(filters);
      if (binding.isSuspended()) {
        binding.resume();
      }
    },

    /** Resume the suspended item bindings of tables (on the first visit of a page). */
    resumeTables: function (ids) {
      ids.forEach(function (id) {
        var binding = this.byId(id).getBinding("items");
        if (binding && binding.isSuspended()) {
          binding.resume();
        }
      }.bind(this));
    },

    /** Reset view model properties ({path: value}) and re-apply a filter. */
    resetFilters: function (values, apply) {
      var view = this.getModel("view");
      Object.keys(values).forEach(function (path) { view.setProperty("/" + path, values[path]); });
      apply.call(this);
    },

    /**
     * The row of a "show children" press: the pressed row (itemPress) or the
     * selected row of the table named in the button's customData.
     */
    pressedRow: function (event, tableId) {
      var item = event.getParameter("listItem");
      return item ? item.getBindingContext().getObject() : this.selectedObject(tableId);
    },

    /** EQ filters from {property: value}; empty values are skipped. */
    eqFilters: function (values) {
      return Object.keys(values).filter(function (name) {
        return values[name] !== "" && values[name] !== undefined && values[name] !== null;
      }).map(function (name) {
        return new Filter(name, FilterOperator.EQ, values[name]);
      });
    },

    /** $search on the table named in the SearchField's customData. */
    onTableSearch: function (event) {
      var table = this.byId(event.getSource().data("table"));
      var query = event.getParameter("query");
      table.getBinding("items").changeParameters({ $search: query ? query : undefined });
    },

    // ── navigation to objects ─────────────────────────────────────────────
    /**
     * An object of a search hit or a notification: command and execution
     * (their pages), catalog, input set (the command's tab), schedule,
     * trigger, service account (their lists), tenant, user, role and the
     * audit log (admin tabs). parentId: the command of an input set.
     */
    openTarget: function (type, id, parentId) {
      var router = this.getRouter();
      var view = this.getModel("view");
      switch (type) {
      case "command":
        router.navTo("command", { id: id });
        break;
      case "execution":
        router.navTo("execution", { id: id });
        break;
      case "inputSet":
        if (parentId) {
          router.navTo("command", { id: parentId, tab: "inputSets" });
        } else {
          router.navTo("commands");
        }
        break;
      case "catalog":
        this.showCommands({ cmdCatalog: id });
        break;
      case "schedule":
        router.navTo("schedules", { tab: "schedules" });
        break;
      case "trigger":
        router.navTo("schedules", { tab: "triggers" });
        break;
      case "account":
        router.navTo("accounts");
        break;
      case "tenant":
        router.navTo("admin", { tab: "tenants" });
        break;
      case "user":
        router.navTo("admin", { tab: "users" });
        break;
      case "role":
        router.navTo("admin", { tab: "roles" });
        break;
      case "log":
        view.setProperty("/logCategory", "security");
        router.navTo("admin", { tab: "logs" });
        break;
      default:
        router.navTo("overview");
      }
    },

    /** The commands page with filters ({cmdCatalog: "sap-utilities", cmdBuiltIn: "false"}). */
    showCommands: function (filters) {
      this.setFilters({ cmdCatalog: "", cmdBuiltIn: "", cmdApproval: "" }, filters);
      this.getRouter().navTo("commands");
    },

    /** The executions page with filters ({exeStatus: "failed"}). */
    showExecutions: function (filters) {
      this.setFilters({ exeStatus: "", exeTrigger: "", exeCommand: "" }, filters);
      this.getRouter().navTo("executions");
    },

    setFilters: function (defaults, filters) {
      var view = this.getModel("view");
      var values = Object.assign(defaults, filters || {});
      Object.keys(values).forEach(function (path) { view.setProperty("/" + path, values[path]); });
    },

    // ── running commands, approvals, executions ───────────────────────────
    /**
     * The execute dialog of a command: its inputs (with defaults) as
     * "key=value" lines, the input sets of the command to choose from.
     */
    openExecute: function (commandId) {
      this.setBusy(true);
      return session.get(this.serviceUrl().replace(/\/$/, "") + models.entityPath("Commands", commandId), this.token())
        .then(function (c) {
          var parameters = models.parseJson(c.parameters, []);
          var input = parameters.map(function (p) {
            return p.key + "=" + (p["default"] !== undefined ? p["default"] : "");
          }).join("\n");
          return this.openDialog("execute", { commandId: c.id, number: c.name, input: input,
            parameters: parameters.map(function (p) {
              return { key: p.key, type: p.type || "string", required: !!p.required, description: p.description || "" };
            }) }).then(function () {
            var select = this.byId("executeInputSet");
            if (select && select.getBinding("items")) {
              select.getBinding("items").filter(this.eqFilters({ commandId: c.id }));
            }
          }.bind(this));
        }.bind(this), this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
    },

    /** Execute the selected command of a table (customData: table) or of the detail page. */
    onRowExecute: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openExecute(row.commandId || row.id);
      }
    },

    /** The execution started (it may already be finished): show it. */
    showStarted: function (execution) {
      this.toast("executionStarted", [execution.commandName || execution.commandId,
        this.formatter.enumText.call(this, execution.status)]);
      this.refreshAll();
      this.getRouter().navTo("execution", { id: execution.id });
    },

    /** Approve or reject the waiting step of an execution (four eyes: not the one who started it). */
    openDecision: function (execution, decision) {
      return this.openDialog("decision", { id: execution.id, number: execution.commandName || execution.id,
        decision: decision || "approve", message: execution.message || "" });
    },

    openCancel: function (execution) {
      return this.openDialog("cancel", { id: execution.id, number: execution.commandName || execution.id });
    },

    /** Retry a failed, cancelled or timed out execution with the same input: opens the new one. */
    retryExecution: function (execution) {
      return this.invokeAction("RetryExecution", { id: execution.id }).then(function (r) {
        this.showStarted(r);
      }.bind(this), this.showError.bind(this));
    },

    /** The event dialog (Execute): triggers whose type matches start their commands. */
    onOpenEvent: function () {
      this.openDialog("event", {});
    },

    showPublished: function (r) {
      this.toast("eventPublished", [r.executions]);
      this.refreshAll();
    },

    // ── content: copy, export, import ─────────────────────────────────────
    openCopy: function (command) {
      return this.openDialog("copy", { id: command.id, number: command.name, newId: command.id + "-copy",
        catalogId: command.builtIn ? "" : command.catalogId });
    },

    showCopied: function (command) {
      this.toast("copied", [command.name]);
      this.refreshAll();
      this.getRouter().navTo("command", { id: command.id });
    },

    /** Export of a catalog with its commands: download as a JSON file. */
    exportCatalog: function (id) {
      this.invokeAction("ExportCatalog", { id: id }).then(function (r) {
        var blob = new Blob([this.formatter.prettyJson(r.content)], { type: "application/json" });
        var link = document.createElement("a");
        link.href = URL.createObjectURL(blob);
        link.download = "catalog-" + id + "-" + new Date().toISOString().substring(0, 10) + ".json";
        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
        window.setTimeout(function () { URL.revokeObjectURL(link.href); }, 1000);
        this.toast("exported", [id]);
      }.bind(this), this.showError.bind(this));
    },

    /** A file chosen in the import dialog fills the text. */
    onImportFile: function (event) {
      var file = event.getParameter("files") && event.getParameter("files")[0];
      if (!file) {
        return;
      }
      var reader = new FileReader();
      reader.onload = function () {
        this.getModel("view").setProperty("/form/import/content", String(reader.result || ""));
      }.bind(this);
      reader.readAsText(file);
    },

    showImported: function (catalog) {
      this.toast("imported", [catalog.name, catalog.commandCount || 0]);
      this.refreshAll();
    },

    /** The secret of a new service account or a rotated one: shown once. */
    showSecret: function (account) {
      this.getModel("view").setProperty("/secret", { id: account.id, name: account.name, secret: account.secret || "" });
      this._dialogs = this._dialogs || {};
      if (!this._dialogs.secret) {
        this._dialogs.secret = Fragment.load({ id: this.getView().getId(), name: "uim.customeridentity.fragment.SecretDialog",
          controller: this }).then(function (dialog) {
          this.getView().addDependent(dialog);
          return dialog;
        }.bind(this));
      }
      this._dialogs.secret.then(function (dialog) { dialog.open(); });
      this.refreshAll();
    },

    onCopySecret: function () {
      var secret = this.getModel("view").getProperty("/secret/secret");
      if (navigator.clipboard) {
        navigator.clipboard.writeText(secret).then(function () { this.toast("secretCopied"); }.bind(this),
          function () { /* not allowed: the user copies it by hand */ });
      }
    },

    onCloseSecret: function () {
      this.getModel("view").setProperty("/secret/secret", "");
      this._dialogs.secret.then(function (dialog) { dialog.close(); });
    },

    // ── dialogs ─────────────────────────────────────────────────────────────
    /** Prefill of a dialog opened from a toolbar (override). */
    dialogPrefill: function () {
      return {};
    },

    /** Open the dialog of a form key: reset the form to its defaults plus prefill, load the fragment once. */
    openDialog: function (key, prefill) {
      var def = DIALOGS[key];
      this._dialogs = this._dialogs || {};
      this._current = key;
      this.getModel("view").setProperty("/form/" + key, Object.assign(models.emptyForms()[key], prefill || {}));
      if (!this._dialogs[key]) {
        this._dialogs[key] = Fragment.load({
          id: this.getView().getId(),
          name: "uim.customeridentity.fragment." + def.fragment,
          controller: this
        }).then(function (dialog) {
          this.getView().addDependent(dialog);
          return dialog;
        }.bind(this));
      }
      return this._dialogs[key].then(function (dialog) {
        this._openDialogControl = dialog;
        dialog.open();
        return dialog;
      }.bind(this));
    },

    onOpenDialog: function (event) {
      var key = event.getSource().data("dialog");
      this.openDialog(key, this.dialogPrefill(key));
    },

    onCloseDialog: function () {
      if (this._openDialogControl) {
        this._openDialogControl.close();
      }
    },

    /** Edit the selected row in its dialog (customData: table, dialog), with the full entity (not only the shown columns). */
    onEdit: function (event) {
      var source = event.getSource();
      var context = this.selected(source.data("table"));
      if (context) {
        this.editEntity(source.data("dialog"), context.getPath());
      }
    },

    /** Load an entity ("/Commands('echo')") and open its dialog. */
    editEntity: function (dialog, path) {
      this.setBusy(true);
      return session.get(this.serviceUrl().replace(/\/$/, "") + path, this.token()).then(function (row) {
        this.editRow(dialog, row);
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    /**
     * Lists become text: properties one per line, others "a, b"; only the
     * members named like a dialog field are copied. Secrets come back
     * masked: the fields stay empty (empty keeps the stored value).
     */
    editRow: function (dialog, row) {
      var form = models.emptyForms()[dialog];
      var perLine = ["values", "input", "inputMapping"];
      Object.keys(form).forEach(function (name) {
        if (row[name] !== undefined && row[name] !== null) {
          form[name] = Array.isArray(row[name]) ? row[name].join(perLine.indexOf(name) >= 0 ? "\n" : ", ") : row[name];
        }
      });
      ["parameters", "steps", "outputs"].forEach(function (name) {
        if (typeof form[name] === "string" && form[name]) {
          form[name] = this.formatter.prettyJson(form[name]);
        }
      }.bind(this));
      ["password", "adminPassword"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = "";
        }
      });
      ["maxCommands", "maxExecutionsPerDay", "maxSchedules", "timeoutSeconds"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = row[name] ? String(row[name]) : "";
        }
      });
      form.edit = true;
      this.openDialog(dialog, form);
    },

    /** A MultiComboBox (customData target = form path, e.g. "/form/user/roles") → form text "a, b". */
    onListSelect: function (event) {
      var source = event.getSource();
      this.getModel("view").setProperty(source.data("target"), source.getSelectedKeys().join(", "));
    },

    /** MultiComboBox of the user dialog → form text "Viewer, Developer". */
    onUserRoles: function (event) {
      this.getModel("view").setProperty("/form/user/roles", event.getSource().getSelectedKeys().join(", "));
    },

    /** MultiComboBox of the role dialog → form text "Read, Execute". */
    onRoleScopes: function (event) {
      this.getModel("view").setProperty("/form/role/scopes", event.getSource().getSelectedKeys().join(", "));
    },

    /** The current form, or null (toast) if a required field is empty. */
    currentForm: function () {
      var key = this._current;
      var form = Object.assign({}, this.getModel("view").getProperty("/form/" + key));
      var missing = (DIALOGS[key].required || []).some(function (name) {
        return form[name] === "" || form[name] === undefined || form[name] === null;
      });
      if (missing) {
        this.toast("requiredMissing");
        return null;
      }
      return form;
    },

    /**
     * Save the current dialog: an unbound action (def.action), an entity
     * create (def.set) through a separate, unrendered list binding or a
     * PATCH of an existing entity (def.patch). Closes and refreshes on success.
     */
    onSave: function () {
      var form = this.currentForm();
      if (!form) {
        return;
      }
      var def = DIALOGS[this._current];
      var done = function (result) {
        if (def.result) {
          if (!def.keepOpen) {
            this.onCloseDialog();
          }
          this[def.result](result || {}, form);
          return;
        }
        this.onCloseDialog();
        if (def.action) {
          this.toast(def.doneText, [this.rowName(result || {}, form), this.formatter.enumText.call(this, (result || {}).status)]);
        } else {
          this.toast(form.edit ? "saved" : def.createdText || "created");
        }
        this.refreshAll();
      }.bind(this);
      if (def.action) {
        this.invokeAction(def.action(form), def.payload(form)).then(done, this.showError.bind(this));
        return;
      }
      if (def.patch && def.patch(form)) {
        this.setBusy(true);
        session.patch(this.serviceUrl(), models.entityPath(def.set, def.patch(form)), def.payload(form), this.token())
          .then(function () { done(); }, this.showError.bind(this)).finally(function () {
            this.setBusy(false);
          }.bind(this));
        return;
      }
      var binding = this.getModel().bindList("/" + def.set);
      var created = binding.create(def.payload(form), true);
      this.setBusy(true);
      created.created().then(function () {
        if (def.createdResult) {
          this.onCloseDialog();
          this[def.createdResult](created.getObject() || {}, form);
          return;
        }
        done();
      }.bind(this), function (error) {
        if (!error.canceled) {
          this.showError(error);
        }
        created.delete().catch(function () { /* transient context already gone */ });
      }.bind(this)).finally(function () {
        this.setBusy(false);
        binding.destroy();
      }.bind(this));
    },

    /** PATCH an entity directly (members of {name: value}); resolves when done. */
    patchEntity: function (set, key, payload) {
      return session.patch(this.serviceUrl(), models.entityPath(set, key), payload, this.token());
    },

    /** Selected row context of a table, or null (toast). */
    selected: function (tableId) {
      var item = this.byId(tableId).getSelectedItem();
      if (!item) {
        this.toast("selectFirst");
        return null;
      }
      return item.getBindingContext();
    },

    /** Delete the selected row of the table named in the button's customData. */
    onDelete: function (event) {
      var context = this.selected(event.getSource().data("table"));
      if (!context) {
        return;
      }
      this.confirm("confirmDelete", [this.rowName(context.getObject())]).then(function () {
        return context.delete().then(function () {
          this.toast("deleted");
          this.refreshAll();
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    /** Selected row's object of a table (customData: table), or null (toast). */
    selectedObject: function (tableId) {
      var context = this.selected(tableId);
      return context ? context.getObject() : null;
    },

    /** Open an action dialog (customData: dialog, table) prefilled with the id (and members) of the selected row. */
    onRowDialog: function (event) {
      var source = event.getSource();
      var row = this.selectedObject(source.data("table"));
      if (row) {
        this.openDialog(source.data("dialog"), this.actionPrefill(source.data("dialog"), row));
      }
    },

    /** Prefill of an action dialog from the selected row (override). */
    actionPrefill: function (dialog, row) {
      return { id: row.id, number: this.rowName(row) };
    },

    /** The name of a row in messages: the form's name of it, name, display name or id. */
    rowName: function (row, form) {
      return (form && form.number) || row.name || row.displayName || row.id || "";
    }
  });
});
