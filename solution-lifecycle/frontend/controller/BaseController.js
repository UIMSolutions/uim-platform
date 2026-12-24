sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/solutionlifecycle/model/formatter",
  "uim/solutionlifecycle/model/models",
  "uim/solutionlifecycle/model/session",
  "uim/solutionlifecycle/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit,
   * delete, unbound OData actions, the lifecycle of solutions (deploy,
   * update, undeploy, subscribe) with its operations, and table filters.
   * The header (search, notifications, help, user menu) is in the App
   * controller.
   */
  return Controller.extend("uim.solutionlifecycle.controller.BaseController", {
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

    /** "prod · com.example" */
    joinDot: function () {
      return Array.prototype.filter.call(arguments, Boolean).join(" · ");
    },

    /** Deploy, update and undeploy wait for the running operation of the solution. */
    canRun: function (allowed, busy, status) {
      return formatter.bool(allowed) && !!status && !formatter.bool(busy);
    },

    /** "1.2.0 available" */
    updateText: function (version) {
      return version ? this.text("updateTo", [version]) : "";
    },

    both: function (a, b) {
      return formatter.bool(a) && formatter.bool(b);
    },

    /** Whether the deployment descriptor of an archive is known. */
    validatedText: function (value) {
      return this.text(formatter.bool(value) ? "descriptorValid" : "descriptorMissing");
    },

    hasText: function (text) {
      return !!text;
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

    /** Root of the REST API (search, notifications): "/api/v1/slm". */
    apiRoot: function () {
      return "/api/v1/slm";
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

    /** IconTabBar selection → URL with the other arguments of the route ({id} of the solution page); keeps the history clean. */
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
     * An object of a search hit or a notification: solution (its page),
     * operation (its dialog on the operations page), archive and subscription
     * (their lists), tenant, user, role and the audit log (admin tabs).
     */
    openTarget: function (type, id) {
      var router = this.getRouter();
      var view = this.getModel("view");
      switch (type) {
      case "solution":
        router.navTo("solution", { id: id });
        break;
      case "operation":
        this.showWith("operations", { opStatus: "", opType: "", opActive: "" });
        if (id) {
          this.openOperation(id);
        }
        break;
      case "archive":
        router.navTo("archives");
        break;
      case "subscription":
        this.showSubscriptions({});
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

    /** Set view model filters (defaults for the rest) and open a page. */
    showWith: function (route, defaults, filters) {
      var view = this.getModel("view");
      var values = Object.assign({}, defaults, filters || {});
      Object.keys(values).forEach(function (path) { view.setProperty("/" + path, values[path]); });
      this.getRouter().navTo(route);
    },

    /** The solutions with filters ({solStatus: "failed"}). */
    showSolutions: function (filters) {
      this.showWith("solutions", { solStatus: "", solType: "", solBusy: "", solUpdate: "" }, filters);
    },

    /** The operations with filters ({opActive: "true"}). */
    showOperations: function (filters) {
      this.showWith("operations", { opStatus: "", opType: "", opActive: "" }, filters);
    },

    /** The subscriptions with filters ({subStatus: "subscribed"}). */
    showSubscriptions: function (filters) {
      this.showWith("subscriptions", { subStatus: "" }, filters);
    },

    // ── lifecycle of solutions ────────────────────────────────────────────
    /** The archives for the selects of the deploy and update dialogs (of one MTA id, if given), newest first. */
    loadArchiveChoices: function (mtaId) {
      var filter = mtaId ? "&$filter=" + encodeURIComponent("mtaId eq '" + mtaId.replace(/'/g, "''") + "'") : "";
      return session.get(this.serviceUrl() + "MtaArchives?$orderby=createdAt%20desc&$top=500&$select=id,mtaId,mtaVersion,namespace"
        + filter, this.token()).then(function (r) {
        var choices = (r.value || []).map(function (a) {
          return { id: a.id, mtaId: a.mtaId, mtaVersion: a.mtaVersion, namespace: a.namespace || "",
            text: a.mtaId + " " + a.mtaVersion + (a.namespace ? " (" + a.namespace + ")" : "") };
        });
        this.getModel("view").setProperty("/archiveChoices", choices);
        return choices;
      }.bind(this), function (error) {
        this.showError(error);
        return null;
      }.bind(this));
    },

    /** Deploy an archive: the given one, or with the choice of all. */
    openDeploy: function (archive) {
      return this.loadArchiveChoices().then(function (choices) {
        if (!choices) {
          return;
        }
        if (!choices.length) {
          this.toast("noArchiveYet");
          return;
        }
        this.openDialog("deploy", { archiveId: archive ? archive.id : choices[0].id });
      }.bind(this));
    },

    /** Update a solution to another version of its MTA; the newer version found by the backend is proposed. */
    openUpdate: function (solution) {
      return this.loadArchiveChoices(solution.mtaId).then(function (choices) {
        if (!choices) {
          return;
        }
        var fitting = choices.filter(function (c) { return c.namespace === (solution.namespace || ""); });
        if (!fitting.length) {
          this.toast("noArchiveOf", [solution.mtaId]);
          return;
        }
        this.getModel("view").setProperty("/archiveChoices", fitting);
        this.openDialog("update", { id: solution.id, number: solution.mtaId, current: solution.mtaVersion,
          archiveId: solution.updateArchiveId || fitting[0].id, extensionDescriptor: solution.extensionDescriptor || "" });
      }.bind(this));
    },

    undeploy: function (solution) {
      return this.confirm("confirmUndeploy", [solution.mtaId, solution.mtaVersion]).then(function () {
        return this.invokeAction("UndeployMta", { id: solution.id }).then(this.onOperationStarted.bind(this),
          this.showError.bind(this));
      }.bind(this));
    },

    unsubscribe: function (subscription) {
      return this.confirm("confirmUnsubscribe", [subscription.mtaId, subscription.providerTenantId]).then(function () {
        return this.invokeAction("UnsubscribeMta", { id: subscription.id }).then(this.onOperationStarted.bind(this),
          this.showError.bind(this));
      }.bind(this));
    },

    /** An operation was started: say so, follow it (App controller) and show its progress. */
    onOperationStarted: function (operation) {
      this.toast("operationStarted", [formatter.enumText.call(this, operation.operationType), operation.mtaId]);
      this.publish("started");
      this.openOperation(operation.id);
    },

    publish: function (name) {
      this.getOwnerComponent().getEventBus().publish("operations", name);
    },

    /** Re-read the page while operations make progress (published by the App controller), only when it is shown. */
    followOperations: function (route) {
      this.getOwnerComponent().getEventBus().subscribe("operations", "progress", function () {
        if (this.getModel("view").getProperty("/page") === route) {
          this.refreshAll();
        }
      }, this);
    },

    /** The progress and log of an operation, in the dialog of the App controller. */
    openOperation: function (id) {
      this.getOwnerComponent().getEventBus().publish("operations", "open", { id: id });
    },

    /** Row press or button on a row whose object is an operation. */
    onOpenOperation: function (event) {
      var item = event.getParameter("listItem") || event.getSource();
      this.openOperation(item.getBindingContext().getProperty("id"));
    },

    /** Button on a solution or subscription: its last operation. */
    onLastOperation: function (event) {
      this.openOperation(event.getSource().getBindingContext().getProperty("lastOperationId"));
    },

    onOpenSolution: function (event) {
      var item = event.getParameter("listItem") || event.getSource();
      this.getRouter().navTo("solution", { id: item.getBindingContext().getProperty("id") });
    },

    onDeploy: function () {
      this.openDeploy();
    },

    /** Take the facts of a chosen file; a JSON descriptor also gives id, version and description. */
    onArchiveFile: function (event) {
      var file = (event.getParameter("files") || [])[0];
      var view = this.getModel("view");
      if (!file) {
        return Promise.resolve();
      }
      if (/\.json$/i.test(file.name)) {
        return file.text().then(function (text) {
          view.setProperty("/form/archive/descriptor", text);
          this.onDescriptorChange();
        }.bind(this));
      }
      view.setProperty("/form/archive/fileName", file.name);
      view.setProperty("/form/archive/fileSizeBytes", String(file.size));
      view.setProperty("/form/archive/checksum", "");
      if (!window.crypto || !window.crypto.subtle) {
        return Promise.resolve(); // no secure context: the checksum can be entered
      }
      return file.arrayBuffer().then(function (data) {
        return window.crypto.subtle.digest("SHA-256", data);
      }).then(function (hash) {
        view.setProperty("/form/archive/checksum", Array.prototype.map.call(new Uint8Array(hash), function (b) {
          return ("0" + b.toString(16)).slice(-2);
        }).join(""));
      });
    },

    /** The descriptor supplies id, version and description. */
    onDescriptorChange: function () {
      var view = this.getModel("view");
      var form = view.getProperty("/form/archive");
      var facts = models.descriptorFacts(form.descriptor);
      if (facts) {
        view.setProperty("/form/archive/mtaId", facts.mtaId);
        view.setProperty("/form/archive/mtaVersion", facts.mtaVersion);
        if (!form.description) {
          view.setProperty("/form/archive/description", facts.description);
        }
      }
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
          name: "uim.solutionlifecycle.fragment." + def.fragment,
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

    /** Load an entity ("/MtaArchives('shop-1.0.0')") and open its dialog. */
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
      ["maxSolutions", "maxSubscriptions", "maxUsers", "fileSizeBytes"].forEach(function (name) {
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

    /** MultiComboBox of the user dialog → form text "Viewer, Deployer". */
    onUserRoles: function (event) {
      this.getModel("view").setProperty("/form/user/roles", event.getSource().getSelectedKeys().join(", "));
    },

    /** MultiComboBox of the role dialog → form text "Read, Deploy". */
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
      return (form && form.number) || row.name || (row.mtaId ? row.mtaId + " " + (row.mtaVersion || "") : "")
        || row.displayName || row.userId || row.id || "";
    }
  });
});
