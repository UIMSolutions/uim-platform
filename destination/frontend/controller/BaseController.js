sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/applicationvulnerability/model/formatter",
  "uim/applicationvulnerability/model/models",
  "uim/applicationvulnerability/model/session",
  "uim/applicationvulnerability/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit,
   * delete, unbound OData actions, scans, the status of findings, exception
   * requests and decisions, and table filters. The
   * header (search, notifications, help, user menu) is in the App controller.
   */
  return Controller.extend("uim.applicationvulnerability.controller.BaseController", {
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

    /** Selects: "web-shop (Production)" */
    nameWithStatus: function (name, status) {
      return status ? name + " (" + formatter.enumText.call(this, status) + ")" : name;
    },

    /** Texts of enumeration values in bindings ("inProgress" → "In progress"). */
    enumText: function (value) {
      return formatter.enumText.call(this, value);
    },

    /** Risk of an application: its highest active severity; "none" → "No open findings". */
    riskText: function (level) {
      return !level || level === "none" ? this.text("riskNone") : formatter.enumText.call(this, level);
    },

    /** Authentication mode: "Built-in login (JWT)" */
    modeText: function (mode) {
      return mode ? this.text("mode_" + mode) : "";
    },

    /** "5 minutes ago", or "Never scanned". */
    scannedText: function (time) {
      return time ? formatter.relativeTime(time) : this.text("neverScanned");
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

    /** Root of the REST API (search, notifications): "/api/v1/application-vulnerability". */
    apiRoot: function () {
      return "/api/v1/application-vulnerability";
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
     * An object of a search hit or a notification: application, component
     * and finding (on their application), advisory, exception, user, role, log.
     */
    openTarget: function (type, id, parentId) {
      var router = this.getRouter();
      var view = this.getModel("view");
      switch (type) {
      case "application":
        router.navTo("application", { id: id });
        break;
      case "component":
        router.navTo("application", { id: parentId || id, tab: "components" });
        break;
      case "finding":
        if (parentId) {
          router.navTo("application", { id: parentId, tab: "findings" });
        } else {
          this.showFindings({ findingSpecial: "" });
        }
        break;
      case "advisory":
        view.setProperty("/advisoryQuery", id);
        router.navTo("advisories");
        break;
      case "exception":
        router.navTo("exceptions");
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

    /** The findings page with filters ({findingSeverity: "critical", findingSpecial: "overdue"}). */
    showFindings: function (filters) {
      var view = this.getModel("view");
      var values = Object.assign({ findingApp: "", findingSeverity: "", findingStatus: "", findingSpecial: "active" },
        filters || {});
      Object.keys(values).forEach(function (path) { view.setProperty("/" + path, values[path]); });
      this.getRouter().navTo("findings");
    },

    /** The applications page with filters ({appEnvironment: "production", appRisk: "critical"}). */
    showApplications: function (filters) {
      var view = this.getModel("view");
      var values = Object.assign({ appEnvironment: "", appRisk: "" }, filters || {});
      Object.keys(values).forEach(function (path) { view.setProperty("/" + path, values[path]); });
      this.getRouter().navTo("applications");
    },

    // ── scanning (Scan) ───────────────────────────────────────────────────
    /** Scan an application against the advisories; resolves with the scan. */
    runScan: function (app) {
      return this.invokeAction("RunScan", { applicationId: app.id }).then(function (scan) {
        this.toast("scanDone", [app.name || app.id, scan.newFindings, scan.resolvedFindings, scan.activeFindings]);
        return scan;
      }.bind(this), function (error) {
        this.showError(error);
        throw error;
      }.bind(this));
    },

    onScanAll: function () {
      this.confirm("confirmScanAll").then(function () {
        this.invokeAction("ScanAll", {}).then(function (r) {
          this.toast("scanAllDone", [r.applications, r.newFindings, r.resolvedFindings, r.activeFindings]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    /** Import dialog of an application (one "name@version" per line). */
    openImport: function (app) {
      this.openDialog("import", { applicationId: app.id, number: app.name || app.id,
        ecosystem: this.defaultEcosystem(app.runtime) });
    },

    /** The usual ecosystem of a runtime. */
    defaultEcosystem: function (runtime) {
      return ({ java: "maven", nodejs: "npm", python: "pypi", go: "golang", dotnet: "nuget", ruby: "rubygems",
        d: "dub" })[runtime] || "maven";
    },

    /** Result of ImportComponents. */
    showImported: function (r) {
      this.toast("imported", [r.created, r.updated, r.removed, r.newFindings, r.resolvedFindings]);
      this.refreshAll();
    },

    // ── remediation (Remediate) ───────────────────────────────────────────
    /** "CVE-2021-44228 · log4j-core 2.14.1" */
    findingName: function (f) {
      return [f.advisoryId, [f.packageName, f.installedVersion].filter(Boolean).join(" ")].filter(Boolean).join(" · ");
    },

    /** Status dialog of a finding: only the allowed transitions are offered. */
    openStatus: function (finding, status) {
      var choices = (models.TRANSITIONS[finding.status] || []).map(function (s) {
        return { key: s, text: formatter.enumText.call(this, s) };
      }.bind(this));
      if (!choices.length) {
        this.toast("statusFixed", [formatter.enumText.call(this, finding.status)]);
        return;
      }
      this.openDialog("status", { id: finding.id, number: this.findingName(finding), current: finding.status,
        status: status || choices[0].key, choices: choices });
    },

    /** Assignee, due date and note of a finding. */
    openFinding: function (finding) {
      this.openDialog("finding", { id: finding.id, number: this.findingName(finding), assignee: finding.assignee || "",
        note: finding.note || "", dueAt: formatter.toDate(finding.dueAt), edit: true });
    },

    /** A risk acceptance for an active finding (decided by someone else). */
    openExceptionRequest: function (finding) {
      if (!formatter.bool(finding.active) || finding.status === "accepted") {
        this.toast("exceptionNotActive");
        return;
      }
      var until = new Date();
      until.setDate(until.getDate() + 90);
      this.openDialog("exception", { findingId: finding.id, number: this.findingName(finding), expiresAt: until });
    },

    /** Approve or reject a request (Configure); approved ones can only be revoked. */
    openDecision: function (exception) {
      var keys = exception.status === "requested" ? ["approve", "reject"]
        : exception.status === "approved" ? ["revoke"] : [];
      if (!keys.length) {
        this.toast("exceptionDecided", [formatter.enumText.call(this, exception.status)]);
        return;
      }
      this.openDialog("decision", { id: exception.id, number: [exception.advisoryId, exception.applicationName]
        .filter(Boolean).join(" · "), decision: keys[0], choices: keys.map(function (k) {
        return { key: k, text: this.text("decision_" + k) };
      }.bind(this)) });
    },

    // ── row actions with the selected row of a table (customData: table) ──
    onRowStatus: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openStatus(row);
      }
    },

    onRowFinding: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openFinding(row);
      }
    },

    onRowException: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openExceptionRequest(row);
      }
    },

    onRowDecision: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openDecision(row);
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
          name: "uim.applicationvulnerability.fragment." + def.fragment,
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

    /** Edit the selected row in its dialog (customData: table, dialog): copy the matching members. */
    onEdit: function (event) {
      var source = event.getSource();
      var context = this.selected(source.data("table"));
      if (context) {
        this.editRow(source.data("dialog"), context.getObject(), this.dialogPrefill(source.data("dialog")));
      }
    },

    /**
     * Lists become text ("a, b"), timestamps DatePicker dates; only the
     * members named like a dialog field are copied.
     */
    editRow: function (dialog, row, extra) {
      var form = models.emptyForms()[dialog];
      Object.keys(form).forEach(function (name) {
        if (row[name] !== undefined && row[name] !== null) {
          form[name] = Array.isArray(row[name]) ? row[name].join(", ") : row[name];
        }
      });
      ["expiresAt", "publishedAt", "dueAt"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = formatter.toDate(row[name]); // DatePicker dateValue
        }
      });
      if (form.cvssScore !== undefined) {
        form.cvssScore = row.cvssScore ? String(row.cvssScore) : "";
      }
      Object.keys(extra || {}).forEach(function (name) {
        if (row[name] === undefined || row[name] === null || row[name] === "") {
          form[name] = extra[name];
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

    /** MultiComboBox of the role dialog → form text "Read, Remediate". */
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

    /** The name of a row in messages: the form's name of it, name, display name, advisory or id. */
    rowName: function (row, form) {
      return (form && form.number) || row.key || row.name || row.displayName || row.advisoryId || row.title || row.id || "";
    }
  });
});
