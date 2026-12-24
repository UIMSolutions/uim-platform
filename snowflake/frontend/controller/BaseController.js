sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/snowflake/model/formatter",
  "uim/snowflake/model/models",
  "uim/snowflake/model/session",
  "uim/snowflake/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /** Operations that stop something: they ask before they run (texts "confirm_<action>"). */
  var CONFIRMED = ["SuspendAccount", "RevokeConnector", "RevokeShare", "DropDatabase", "CancelRequest"];

  /** Filters of the lists behind the summaries of the notifications. */
  var KIND_FILTERS = {
    sharesStale: { stale: "true" },
    warehousesAlwaysOn: { status: "started", autoSuspend: "0" },
    requestsPending: { status: "pending" },
    requestFailed: { status: "failed" }
  };

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit,
   * delete, unbound OData actions, the operations on accounts and what
   * lives in them, and table filters.
   * The header (search, notifications, help, user menu) is in the App
   * controller.
   */
  return Controller.extend("uim.snowflake.controller.BaseController", {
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

    /** Texts of enumeration values in bindings ("pending" → "Pending"). */
    enumText: function (value) {
      return formatter.enumText.call(this, value);
    },

    /** "Stored – leave empty to keep it" for secrets that are set. */
    secretPlaceholder: function (stored) {
      return formatter.bool(stored) ? this.text("secretKeep") : "";
    },

    /** Authentication mode: "Built-in login (JWT)" */
    modeText: function (mode) {
      return mode ? this.text("mode_" + mode) : "";
    },

    // OData V4 hands expression bindings formatted values ("No" for false): formatters get the raw ones
    /** Yes / No of a boolean. */
    yesNo: function (value) {
      return this.text(formatter.bool(value) ? "yes" : "no");
    },

    yesNoState: function (value) {
      return formatter.bool(value) ? "Success" : "None";
    },

    /** "5 min"; warehouses without auto suspend run (and cost) until somebody stops them. */
    autoSuspendText: function (value) {
      return formatter.seconds(value) || this.text("never");
    },

    autoSuspendState: function (value) {
      return formatter.num(value) === 0 ? "Warning" : "None";
    },

    /** Shares that were not synchronized for a day stand out. */
    staleState: function (stale) {
      return formatter.bool(stale) ? "Warning" : "None";
    },

    /** "Marketing Insights · rejected because …" */
    joinDot: function () {
      return Array.prototype.filter.call(arguments, Boolean).join(" · ");
    },

    /** Activate is offered for every state but active, suspend for active accounts (Manage). */
    canActivate: function (canManage, status) {
      return formatter.bool(canManage) && !!status && status !== "active";
    },

    canSuspend: function (canManage, status) {
      return formatter.bool(canManage) && status === "active";
    },

    isPending: function (status) {
      return status === "pending";
    },

    isSuspended: function (status) {
      return status === "suspended";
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

    /** Root of the REST API (search, notifications): "/api/v1/snowflake". */
    apiRoot: function () {
      return "/api/v1/snowflake";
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
        view.setProperty("/routeArgs", args);
        if (onMatched) {
          onMatched.call(this, tab, args);
        }
      }, this);
    },

    /** IconTabBar selection → URL with the other arguments of the route ({id} of the account page); keeps the history clean. */
    onTabSelect: function (event) {
      var view = this.getModel("view");
      var args = Object.assign({}, view.getProperty("/routeArgs"), { tab: event.getParameter("key") });
      this.getRouter().navTo(view.getProperty("/page"), args, true);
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
     * An object of a search hit or a notification: an account (its page),
     * what lives in one (its tab on the account page), a request (the list),
     * tenant, user, role and the audit log (admin tabs). Without an id (a
     * summary such as "3 shares are out of date") the list opens.
     */
    openTarget: function (type, id, accountId, kind) {
      var router = this.getRouter();
      var view = this.getModel("view");
      var route = models.TYPES[type];
      if (route) {
        if (type === "account" && id) {
          router.navTo("account", { id: id });
        } else if (!id || type === "request") {
          this.showList(route, KIND_FILTERS[kind]);
        } else if (accountId) {
          router.navTo("account", { id: accountId, tab: route });
        } else {
          // notifications name the resource only: look up its account
          session.get(this.serviceUrl().replace(/\/$/, "") + models.entityPath(models.RESOURCES[route].set, id),
            this.token()).then(function (row) {
            router.navTo("account", { id: row.accountId, tab: route });
          }, function () {
            this.showList(route); // deleted in the meantime
          }.bind(this));
        }
        return;
      }
      switch (type) {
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

    /** Open a list with filters ("warehouses", {status: "started"}); the other filters are cleared. */
    showList: function (route, filters) {
      this.getModel("view").setProperty("/filters/" + route, Object.assign(models.emptyFilters()[route], filters || {}));
      if (this.getModel("view").getProperty("/page") === route) {
        this.getOwnerComponent().getEventBus().publish("lists", "filter", { route: route }); // no navigation: re-filter
        return;
      }
      this.getRouter().navTo(route);
    },

    // ── accounts and what lives in them ───────────────────────────────────
    /** [{id, name, …}] of an entity set for selects and filters, kept in the view model; [] on errors. */
    loadChoices: function (path, query) {
      var view = this.getModel("view");
      return session.get(this.serviceUrl() + query, this.token()).then(function (r) {
        view.setProperty(path, r.value || []);
        return r.value || [];
      }, function (error) {
        this.showError(error);
        return [];
      }.bind(this));
    },

    loadAccountChoices: function () {
      return this.loadChoices("/accountChoices", "Accounts?$orderby=name&$top=500&$select=id,name,status");
    },

    /** The connectors of an account for the share dialog, with an empty choice (a share needs none). */
    loadConnectorChoices: function (accountId) {
      return this.loadChoices("/connectorChoices", "Connectors?$orderby=name&$top=500&$select=id,name,status&$filter=" +
        encodeURIComponent("accountId eq '" + String(accountId).replace(/'/g, "''") + "'")).then(function (choices) {
        this.getModel("view").setProperty("/connectorChoices", [{ id: "", name: this.text("noConnector") }].concat(choices));
      }.bind(this));
    },

    /** Another account in the share dialog: its connectors. */
    onShareAccount: function () {
      var view = this.getModel("view");
      view.setProperty("/form/share/connectorId", "");
      this.loadConnectorChoices(view.getProperty("/form/share/accountId"));
    },

    /** New resource (customData: dialog). What lives in an account needs one: that of the page, or the first as proposal. */
    onCreate: function (event) {
      var dialog = event.getSource().data("dialog");
      if (!("accountId" in models.emptyForms()[dialog])) {
        this.openDialog(dialog);
        return;
      }
      this.loadAccountChoices().then(function (choices) {
        var view = this.getModel("view");
        var proposed = view.getProperty("/accountId") || view.getProperty("/filters/" + view.getProperty("/page") + "/accountId");
        var accountId = proposed || (choices[0] || {}).id;
        if (!accountId) {
          this.toast("noAccountYet");
          return;
        }
        if (dialog === "share") {
          this.loadConnectorChoices(accountId);
        }
        this.openDialog(dialog, { accountId: accountId });
      }.bind(this));
    },

    /** Edit the selected row (customData: table, dialog). */
    onEditRow: function (event) {
      var context = this.selected(event.getSource().data("table"));
      var dialog = event.getSource().data("dialog");
      if (!context) {
        return;
      }
      if (dialog === "share") {
        this.requestRow(context).then(function (row) {
          return this.loadConnectorChoices(row.accountId);
        }.bind(this)).then(function () {
          this.editEntity(dialog, context.getPath());
        }.bind(this));
        return;
      }
      this.editEntity(dialog, context.getPath());
    },

    /** The complete entity of a row: rows hold only the properties their columns show ($select). */
    requestRow: function (context) {
      return session.get(this.serviceUrl().replace(/\/$/, "") + context.getPath(), this.token());
    },

    /** Run an OData action on the selected row (customData: table, action); costly ones ask first ("confirm_<action>"). */
    onOperation: function (event) {
      var source = event.getSource();
      var row = this.selectedObject(source.data("table"));
      if (row) {
        this.operate(source.data("action"), row);
      }
    },

    operate: function (action, row) {
      var name = this.rowName(row);
      var ask = CONFIRMED.indexOf(action) >= 0 ? this.confirm("confirm_" + action, [name]) : Promise.resolve();
      return ask.then(function () {
        return this.invokeAction(action, { id: row.id }).then(function (result) {
          this.toast("statusChanged", [name, this.enumText(result.status)]);
          return result;
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    /** Operations with parameters open a dialog for the selected row (customData: table, dialog). */
    onOperationDialog: function (event) {
      var source = event.getSource();
      var context = this.selected(source.data("table"));
      if (context) {
        this.requestRow(context).then(function (row) {
          this.openOperation(source.data("dialog"), row);
        }.bind(this), this.showError.bind(this));
      }
    },

    openOperation: function (dialog, row) {
      var form = { id: row.id, number: this.rowName(row) };
      if (dialog === "activateAccount") {
        form.organizationUrl = row.organizationUrl || "";
        form.activationUrl = row.activationUrl || "";
      } else if (dialog === "enroll") {
        form.bdcTenantId = row.bdcTenantId || "";
      } else if (dialog === "complete") {
        // "" creates the account from the request
        this.loadAccountChoices().then(function (choices) {
          this.getModel("view").setProperty("/completeChoices",
            [{ id: "", name: this.text("createFromRequest") }].concat(choices));
          this.openDialog(dialog, form);
        }.bind(this));
        return;
      }
      this.openDialog(dialog, form);
    },

    /** Set the state directly: the next states of the state machine come from the backend (customData: table, resource). */
    onChangeState: function (event) {
      var source = event.getSource();
      var context = this.selected(source.data("table"));
      if (!context) {
        return;
      }
      this.requestRow(context).then(function (row) {
        this.openState(source.data("resource"), row);
      }.bind(this), this.showError.bind(this));
    },

    openState: function (resource, row) {
      var next = models.list(row.nextStatuses);
      if (!next.length) {
        this.toast("noTransition", [this.rowName(row), this.enumText(row.status)]);
        return;
      }
      this.openDialog("state", { id: row.id, number: this.rowName(row), set: models.RESOURCES[resource].set,
        current: row.status, status: next[0], choices: next.map(function (s) { return { key: s }; }) });
    },

    /** Delete the selected row; accounts take what lives in them along, so they ask with their own text. */
    onDeleteRow: function (event) {
      var source = event.getSource();
      var context = this.selected(source.data("table"));
      if (context) {
        this.deleteContext(context, source.data("resource") === "accounts" ? "confirmDeleteAccount" : "confirmDelete")
          .then(this.refreshAll.bind(this));
      }
    },

    /** Confirm and delete an entity; resolves only when it is gone. */
    deleteContext: function (context, question) {
      return new Promise(function (resolve) {
        this.confirm(question, [this.rowName(context.getObject())]).then(function () {
          context.delete().then(function () {
            this.toast("deleted");
            resolve();
          }.bind(this), this.showError.bind(this));
        }.bind(this));
      }.bind(this));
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
          name: "uim.snowflake.fragment." + def.fragment,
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

    /** Load an entity ("/Accounts('analytics')") and open its dialog. */
    editEntity: function (dialog, path) {
      this.setBusy(true);
      return session.get(this.serviceUrl().replace(/\/$/, "") + path, this.token()).then(function (row) {
        this.editRow(dialog, row);
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    /**
     * Lists become text "a, b"; only the members named like a dialog field
     * are copied. Secrets come back masked: the fields stay empty (empty
     * keeps the stored value).
     */
    editRow: function (dialog, row) {
      var form = models.emptyForms()[dialog];
      Object.keys(form).forEach(function (name) {
        if (row[name] !== undefined && row[name] !== null) {
          form[name] = Array.isArray(row[name]) ? row[name].join(", ") : row[name];
        }
      });
      ["password", "adminPassword"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = "";
        }
      });
      ["maxAccounts", "maxWarehouses", "maxUsers"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = row[name] ? String(row[name]) : ""; // 0: the plan's quota
        }
      });
      ["autoSuspend", "retentionDays", "tableCount"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = String(row[name] || 0); // 0 is a value here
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

    /** MultiComboBox of the user dialog → form text "Viewer, DataOperator". */
    onUserRoles: function (event) {
      this.getModel("view").setProperty("/form/user/roles", event.getSource().getSelectedKeys().join(", "));
    },

    /** MultiComboBox of the Snowflake role dialog → form text "USAGE, SELECT". */
    onPrivileges: function (event) {
      this.getModel("view").setProperty("/form/snowflakeRole/privileges", event.getSource().getSelectedKeys().join(", "));
    },

    /** MultiComboBox of the role dialog → form text "Read, Operate". */
    onRoleScopes: function (event) {
      this.getModel("view").setProperty("/form/role/scopes", event.getSource().getSelectedKeys().join(", "));
    },

    /** The current form, or null (message) if a required field is empty. */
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
        var set = typeof def.set === "function" ? def.set(form) : def.set;
        this.setBusy(true);
        session.patch(this.serviceUrl(), models.entityPath(set, def.patch(form)), def.payload(form), this.token())
          .then(function () { done(); }, this.showError.bind(this)).finally(function () {
            this.setBusy(false);
          }.bind(this));
        return;
      }
      var binding = this.getModel().bindList("/" + def.set);
      var created = binding.create(def.payload(form), true);
      this.setBusy(true);
      created.created().then(function () { done(); }, function (error) {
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
      return (form && form.number) || row.name || row.shareName || row.accountName || row.displayName || row.userId || row.id || "";
    }
  });
});
