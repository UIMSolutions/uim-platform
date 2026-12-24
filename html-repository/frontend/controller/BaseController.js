sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/htmlrepository/model/formatter",
  "uim/htmlrepository/model/models",
  "uim/htmlrepository/model/session",
  "uim/htmlrepository/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit,
   * delete, unbound OData actions, deploying and undeploying applications,
   * copying and archiving versions, suspending app hosts and table filters.
   * The header (search, notifications, help, user menu) is in the App
   * controller.
   */
  return Controller.extend("uim.htmlrepository.controller.BaseController", {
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

    /** "orders 1.1.0" */
    appVersionText: function (name, code) {
      return formatter.appVersion(name, code);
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

    /** Root of the REST API (search, notifications, resolve): "/api/v1/html-repository". */
    apiRoot: function () {
      return "/api/v1/html-repository";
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

    /** IconTabBar selection → URL with the other arguments of the route ({id} of the application page); keeps the history clean. */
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
     * An object of a search hit or a notification: app host (the hosts),
     * application (its page), version and file (the tab of their
     * application), route, deployment, tenant, user, role and the audit log
     * (admin tabs).
     */
    openTarget: function (type, id, appId) {
      var router = this.getRouter();
      var view = this.getModel("view");
      switch (type) {
      case "host":
        this.showHosts({});
        break;
      case "app":
        router.navTo("app", { id: id || appId });
        break;
      case "version":
      case "file":
        if (appId) {
          router.navTo("app", { id: appId, tab: "versions" });
        } else {
          this.showApps({});
        }
        break;
      case "deployment":
        if (appId) {
          router.navTo("app", { id: appId, tab: "deployments" });
        } else {
          this.showDeployments({});
        }
        break;
      case "route":
        this.showRoutes({});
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

    /** The app hosts with filters ({hostStatus: "suspended"}). */
    showHosts: function (filters) {
      this.showWith("hosts", { hostStatus: "", hostPlan: "" }, filters);
    },

    /** The applications with filters ({appStatus: "deployed", appHost: "production"}). */
    showApps: function (filters) {
      this.showWith("apps", { appStatus: "", appVisibility: "", appHost: "" }, filters);
    },

    /** The deployment history with filters ({depStatus: "failed"}). */
    showDeployments: function (filters) {
      this.showWith("deployments", { depStatus: "", depOperation: "" }, filters);
    },

    /** The routes with filters ({routeApp: "orders"}). */
    showRoutes: function (filters) {
      this.showWith("routes", { routeApp: "" }, filters);
    },

    // ── repository ────────────────────────────────────────────────────────
    /** The app hosts for the select of the application dialog ([{id, name, plan, status}]). */
    loadHostChoices: function () {
      var view = this.getModel("view");
      return session.get(this.serviceUrl() + "AppHosts?$orderby=name&$top=500&$select=id,name,plan,status", this.token())
        .then(function (r) {
          var choices = (r.value || []).filter(function (h) { return h.plan === "app-host"; });
          view.setProperty("/hostChoices", choices);
          return choices;
        }, function (error) {
          this.showError(error);
          return [];
        }.bind(this));
    },

    /** The applications for the selects of the version and route dialogs ([{id, name, status}]). */
    loadAppChoices: function () {
      var view = this.getModel("view");
      return session.get(this.serviceUrl() + "Apps?$orderby=name&$top=500&$select=id,name,status,activeVersionCode",
        this.token()).then(function (r) {
        var choices = r.value || [];
        view.setProperty("/appChoices", choices);
        return choices;
      }, function (error) {
        this.showError(error);
        return [];
      }.bind(this));
    },

    /** New application: on a host, or with the choice of the hosts (plan app-host). */
    openAppDialog: function (host) {
      this.loadHostChoices().then(function (choices) {
        var h = host || choices.filter(function (c) { return c.status === "active"; })[0] || choices[0];
        if (!h) {
          this.toast("noHostYet");
          return;
        }
        this.openDialog("app", { appHostId: h.id });
      }.bind(this));
    },

    /** New draft version of an application (the next minor version of its latest one). */
    openVersionDialog: function (app) {
      this.openDialog("version", { appId: app.id, appName: app.name,
        versionCode: app.latestVersionCode ? models.nextVersionCode(app.latestVersionCode) : "1.0.0" });
    },

    /** New route: for an application, or with the choice of all applications. */
    openRouteDialog: function (app) {
      this.loadAppChoices().then(function (choices) {
        var a = app || choices[0];
        if (!a) {
          this.toast("noAppYet");
          return;
        }
        this.openDialog("route", { appId: a.id, name: a.name, source: "/" + a.name });
      }.bind(this));
    },

    onNewApp: function () {
      this.openAppDialog();
    },

    onNewRoute: function () {
      this.openRouteDialog();
    },

    /**
     * Deploy a version of an application: the versions that can become
     * active (drafts and deprecated ones: rollback), the given one first.
     */
    openDeploy: function (app, version) {
      return session.get(this.serviceUrl() + "AppVersions?$filter=" + encodeURIComponent("appId eq '" +
        String(app.id).replace(/'/g, "''") + "'") + "&$orderby=createdAt desc&$top=200", this.token()).then(function (r) {
        var choices = (r.value || []).filter(function (v) {
          return v.status === "draft" || v.status === "deprecated";
        });
        if (version) {
          choices = choices.filter(function (v) { return v.id === version.id; });
        }
        if (!choices.length) {
          this.toast(version ? "versionNotDeployable" : "noDeployableVersion", [version ? version.versionCode : app.name]);
          return;
        }
        this.openDialog("deploy", { id: app.id, number: app.name, versionId: choices[0].id, versionCode: choices[0].versionCode,
          choices: choices.map(function (v) {
            return { key: v.id, text: v.versionCode + " · " + formatter.enumText.call(this, v.status) };
          }.bind(this)) });
      }.bind(this), this.showError.bind(this));
    },

    openUndeploy: function (app) {
      if (app.status !== "deployed") {
        this.toast("appNotDeployed", [app.name]);
        return;
      }
      this.openDialog("undeploy", { id: app.id, number: app.name });
    },

    /** Copy a version into a new draft (the next minor version suggested). */
    openCopyVersion: function (version) {
      this.openDialog("copyVersion", { id: version.id, number: version.versionCode,
        versionCode: models.nextVersionCode(version.versionCode) });
    },

    /** Archive a draft or deprecated version: it can no longer be deployed (housekeeping removes it later). */
    archiveVersion: function (version) {
      if (version.status !== "draft" && version.status !== "deprecated") {
        this.toast("versionNotArchivable", [version.versionCode, formatter.enumText.call(this, version.status)]);
        return Promise.resolve();
      }
      return this.confirm("confirmArchive", [version.versionCode]).then(function () {
        return this.invokeAction("ArchiveVersion", { id: version.id }).then(function () {
          this.toast("versionArchived", [version.versionCode]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    /** Upload a file or a ZIP archive into a draft version. */
    openUpload: function (version) {
      if (version.status !== "draft") {
        this.toast("versionReadOnly", [version.versionCode]);
        return;
      }
      this._uploadFile = null;
      this.openDialog("upload", { versionId: version.id, number: version.versionCode });
    },

    /** Suspend (with a reason) or resume an app host. */
    openSuspend: function (host) {
      this.openDialog("suspend", { id: host.id, number: host.name });
    },

    resumeHost: function (host) {
      return this.invokeAction("ResumeHost", { id: host.id }).then(function (row) {
        this.toast("hostResumed", [row.name || host.name]);
        return row;
      }.bind(this), this.showError.bind(this));
    },

    /** The FileUploader of the upload dialog: keep the chosen file (sent with fetch, not with the uploader). */
    onUploadFileChange: function (event) {
      var files = event.getParameter("files");
      this._uploadFile = files && files.length ? files[0] : null;
      var name = this._uploadFile ? this._uploadFile.name : "";
      this.getModel("view").setProperty("/form/upload/fileName", name);
    },

    /** Send the upload: a ZIP archive without a path is extracted, anything else is stored as one file. */
    afterUpload: function (form) {
      var file = this._uploadFile;
      if (!file) {
        this.toast("chooseFile");
        return;
      }
      var archive = models.isArchive(file.name) && !String(form.path || "").trim();
      var url = this.apiRoot() + "/versions/" + encodeURIComponent(form.versionId) + (archive ? "/archive" : "/files");
      var fields = archive ? { root: form.root } : { path: String(form.path || "").trim() || file.name };
      this.setBusy(true);
      session.upload(this.serviceUrl(), url, file, fields, this.token()).then(function (r) {
        this.onCloseDialog();
        if (archive) {
          this.toast("archiveUploaded", [r.files, formatter.bytes(r.bytes)]);
        } else {
          this.toast("fileUploaded", [r.path || file.name]);
        }
        this.refreshAll();
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    /** Download a file of a version (with the token: a fetch, then a link to the blob). */
    downloadFile: function (file) {
      fetch(this.apiRoot() + "/files/" + encodeURIComponent(file.id) + "/content", {
        headers: this.token() ? { Authorization: "Bearer " + this.token() } : {}, credentials: "same-origin"
      }).then(function (response) {
        if (!response.ok) {
          throw Object.assign(new Error(response.statusText), { status: response.status });
        }
        return response.blob();
      }).then(function (blob) {
        var link = document.createElement("a");
        link.href = URL.createObjectURL(blob);
        link.download = file.name || "download";
        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
        window.setTimeout(function () { URL.revokeObjectURL(link.href); }, 1000);
      }).catch(this.showError.bind(this));
    },

    /** Open the deployed application in a new window (content delivery of the service). */
    openContent: function (app) {
      window.open(this.apiRoot() + "/content/" + encodeURIComponent(app.name) + "/", "_blank", "noopener");
    },

    // toolbar buttons working on the selected row (customData: table)
    onSuspendSelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openSuspend(row);
      }
    },

    onResumeSelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.resumeHost(row);
      }
    },

    onDeploySelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openDeploy(row);
      }
    },

    onUndeploySelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openUndeploy(row);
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
          name: "uim.htmlrepository.fragment." + def.fragment,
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

    /** Load an entity ("/Apps('orders')") and open its dialog. */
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
      ["maxAppHosts", "maxApps", "maxUsers", "sizeLimitMb", "priority"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = row[name] ? String(row[name]) : (name === "priority" ? "0" : "");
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
      if (def.result && !def.action && !def.set) {
        this[def.result](form); // handled by the page (upload)
        return;
      }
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
