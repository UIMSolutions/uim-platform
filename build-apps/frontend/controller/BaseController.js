sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/buildapps/model/formatter",
  "uim/buildapps/model/models",
  "uim/buildapps/model/session",
  "uim/buildapps/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /** Tab of the application page per object type (search hits, findings, notifications). */
  var CONTENT_TABS = { page: "pages", entity: "entities", connection: "connections", flow: "flows", member: "members" };

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit
   * with checked JSON fields, delete, unbound OData actions, builds
   * (start, deploy, bundle download) and table filters. The header
   * (search, notifications, help, user menu) is in the App controller.
   */
  return Controller.extend("uim.buildapps.controller.BaseController", {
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

    /** "Page · Orders" → the object of a finding. */
    objectText: function (type, id) {
      return formatter.enumText.call(this, "hit_" + type) + (id ? " · " + id : "");
    },

    /** "Stored – leave empty to keep it" for secrets that are set. */
    secretPlaceholder: function (stored) {
      return formatter.bool(stored) ? this.text("secretKeep") : "";
    },

    /** Authentication mode: "Built-in login (JWT)" */
    modeText: function (mode) {
      return mode ? this.text("mode_" + mode) : "";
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

    /** Root of the REST API (search, notifications, bundle downloads): "/api/v1/build-apps". */
    apiRoot: function () {
      return "/api/v1/build-apps";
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
     * An object of a search hit, a finding or a notification: application
     * (its page), content of an application (its tab), component, build
     * (its page), tenant, user, role and the audit log (admin tabs).
     */
    openTarget: function (type, id, applicationId) {
      var router = this.getRouter();
      var view = this.getModel("view");
      switch (type) {
      case "application":
        router.navTo("application", { id: id });
        break;
      case "page":
      case "entity":
      case "connection":
      case "flow":
      case "member":
        if (applicationId) {
          router.navTo("application", { id: applicationId, tab: CONTENT_TABS[type] });
        } else {
          router.navTo("applications");
        }
        break;
      case "component":
        this.showWith("components", { compCategory: "", compStatus: "" });
        break;
      case "build":
        router.navTo("build", { id: id });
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

    /** The applications page with filters ({appState: "failed", appType: "web"}). */
    showApplications: function (filters) {
      this.showWith("applications", { appType: "", appStatus: "", appState: "" }, filters);
    },

    /** The builds page with filters ({buildStatus: "failed"}). */
    showBuilds: function (filters) {
      this.showWith("builds", { buildStatus: "", buildDeploy: "", buildTarget: "", buildApp: "" }, filters);
    },

    // ── builds ────────────────────────────────────────────────────────────
    /** Start build: for an application, or (without) with the choice of all applications the user may build. */
    openBuildDialog: function (app) {
      var view = this.getModel("view");
      var open = function (choices) {
        view.setProperty("/appChoices", choices);
        var a = app || choices[0];
        if (!a) {
          this.toast("nothingToBuild");
          return;
        }
        var targets = models.targetsOf(a.appType);
        view.setProperty("/targetChoices", targets.map(function (t) { return { key: t }; }));
        this.openDialog("build", { applicationId: a.id, appType: a.appType, version: a.version || "", buildTarget: targets[0] });
      }.bind(this);
      if (app) {
        open([app]);
        return;
      }
      this.setBusy(true);
      session.get(this.serviceUrl() + "Applications?$orderby=name&$top=500&$select=id,name,appType,version,canBuild", this.token())
        .then(function (r) {
          open((r.value || []).filter(function (a) { return a.canBuild; }));
        }, this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
    },

    onOpenBuild: function () {
      this.openBuildDialog();
    },

    /** Another application in the build dialog: its targets and version. */
    onBuildApplication: function () {
      var view = this.getModel("view");
      var id = view.getProperty("/form/build/applicationId");
      var app = view.getProperty("/appChoices").filter(function (a) { return a.id === id; })[0] || {};
      var targets = models.targetsOf(app.appType);
      view.setProperty("/targetChoices", targets.map(function (t) { return { key: t }; }));
      view.setProperty("/form/build/buildTarget", targets[0]);
      view.setProperty("/form/build/version", app.version || "");
    },

    /** Result of the build dialog: message and the build page. */
    showBuild: function (build) {
      this.toast(build.buildStatus === "succeeded" ? "buildSucceeded" : "buildFailed",
        [build.name, build.errors, build.warnings]);
      this.getRouter().navTo("build", { id: build.id });
    },

    showDeployed: function (build) {
      this.toast("buildDeployed", [build.name || build.id]);
      this.afterBuildChange(build);
    },

    /** Hook of the build page: the build has changed. */
    afterBuildChange: function () { /* the tables are refreshed by the action */ },

    /** Take the released build out of service. */
    withdraw: function (build) {
      return this.confirm("confirmWithdraw", [build.name]).then(function () {
        return this.invokeAction("WithdrawBuild", { id: build.id }).then(function (row) {
          this.toast("buildWithdrawn", [build.name]);
          this.afterBuildChange(row);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    /** Download the bundle of a build. */
    downloadBundle: function (build) {
      return this.download("/app-builds/" + encodeURIComponent(build.id) + "/artifact",
        String(build.applicationName || "app").toLowerCase().replace(/[^a-z0-9]+/g, "-") + "-" + (build.version || "1.0.0") + "-" + build.buildTarget + ".json");
    },

    /** Download a file of the REST API with the session's token. */
    download: function (path, fileName) {
      var headers = {};
      if (this.token()) {
        headers.Authorization = "Bearer " + this.token();
      }
      headers["Accept-Language"] = this.getModel("session").getProperty("/language") || "en";
      this.setBusy(true);
      return fetch(this.apiRoot() + path, { headers: headers })
        .then(function (response) {
          if (!response.ok) {
            return response.json().catch(function () { return {}; }).then(function (body) {
              var error = new Error((body.error && body.error.message) || response.statusText);
              error.status = response.status;
              throw error;
            });
          }
          return response.blob();
        }).then(function (blob) {
          var link = document.createElement("a");
          link.href = URL.createObjectURL(blob);
          link.download = fileName;
          document.body.appendChild(link);
          link.click();
          document.body.removeChild(link);
          window.setTimeout(function () { URL.revokeObjectURL(link.href); }, 1000);
          this.toast("downloaded", [fileName]);
        }.bind(this), this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
    },

    // ── JSON documents in dialogs ─────────────────────────────────────────
    /** Format a valid JSON text; mark an invalid one. */
    onJsonChange: function (event) {
      var area = event.getSource();
      var value = area.getValue();
      if (models.isJson(value)) {
        area.setValueState("None");
        area.setValue(formatter.prettyJson(value.trim()));
      } else {
        area.setValueState("Error");
        area.setValueStateText(this.text("invalidJson"));
      }
    },

    /** Rows of the field editor of the entity dialog. */
    onAddField: function () {
      var view = this.getModel("view");
      view.setProperty("/form/entity/fieldRows",
        view.getProperty("/form/entity/fieldRows").concat([{ name: "", type: "text", required: false }]));
    },

    onRemoveField: function (event) {
      var view = this.getModel("view");
      var row = event.getSource().getBindingContext("view").getObject();
      view.setProperty("/form/entity/fieldRows",
        view.getProperty("/form/entity/fieldRows").filter(function (r) { return r !== row; }));
    },

    /** "2 errors, 1 warning" */
    outcomeText: function (errors, warnings) {
      return formatter.outcome.call(this, errors, warnings);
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
          name: "uim.buildapps.fragment." + def.fragment,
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

    /** Load an entity ("/Applications('field-service')") and open its dialog. */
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
      ["password", "adminPassword", "credentials"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = "";
        }
      });
      ["maxApplications", "maxBuildsPerDay", "maxUsers"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = row[name] ? String(row[name]) : "";
        }
      });
      (DIALOGS[dialog].json || []).forEach(function (name) {
        form[name] = formatter.prettyJson(form[name]);
      });
      if (DIALOGS[dialog].fill) {
        DIALOGS[dialog].fill(form);
      }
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

    /** MultiComboBox of the role dialog → form text "Read, Build". */
    onRoleScopes: function (event) {
      this.getModel("view").setProperty("/form/role/scopes", event.getSource().getSelectedKeys().join(", "));
    },

    /** The current form, or null (message) if a required field is empty or a JSON document is broken. */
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
      var broken = (DIALOGS[key].json || []).filter(function (name) { return !models.isJson(form[name]); })[0];
      if (broken) {
        MessageBox.error(this.text("invalidJsonIn", [this.text("json_" + broken)]));
        return null;
      }
      if (DIALOGS[key].collect) {
        DIALOGS[key].collect(form);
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
      return (form && form.number) || row.name || row.displayName || row.userId || row.id || "";
    }
  });
});
