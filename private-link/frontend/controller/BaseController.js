sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/privatelink/model/formatter",
  "uim/privatelink/model/models",
  "uim/privatelink/model/session",
  "uim/privatelink/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit,
   * delete, unbound OData actions, the approval workflow of private
   * endpoints, suspending instances, revoking bindings and table filters.
   * The header (search, notifications, help, user menu) is in the App
   * controller.
   */
  return Controller.extend("uim.privatelink.controller.BaseController", {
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

    /** The state of an instance as shown: "suspended" wins over the state derived from its endpoints. */
    instanceStatusText: function (status, suspended) {
      return formatter.enumText.call(this, formatter.bool(suspended) ? "suspended" : status);
    },

    instanceStatusState: function (status, suspended) {
      return formatter.state(formatter.bool(suspended) ? "suspended" : status);
    },

    instanceStatusIcon: function (status, suspended) {
      return formatter.icon(formatter.bool(suspended) ? "suspended" : status);
    },

    /** Example of a resource ID for the provider chosen in the instance dialog. */
    resourceHint: function (provider) {
      return models.resourceHint(provider);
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

    /** Root of the REST API (search, notifications, resolve): "/api/v1/private-link". */
    apiRoot: function () {
      return "/api/v1/private-link";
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

    /** IconTabBar selection → URL with the other arguments of the route ({id} of the instance page); keeps the history clean. */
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
     * An object of a search hit or a notification: service instance (its
     * page), private endpoint and binding (the tab of their instance, or
     * their list), tenant, user, role and the audit log (admin tabs).
     */
    openTarget: function (type, id, serviceInstanceId) {
      var router = this.getRouter();
      var view = this.getModel("view");
      switch (type) {
      case "instance":
        router.navTo("instance", { id: id });
        break;
      case "endpoint":
        if (serviceInstanceId) {
          router.navTo("instance", { id: serviceInstanceId, tab: "endpoints" });
        } else {
          this.showEndpoints(id ? {} : { epStatus: "pendingAcceptance" });
        }
        break;
      case "binding":
        if (serviceInstanceId) {
          router.navTo("instance", { id: serviceInstanceId, tab: "bindings" });
        } else {
          this.showBindings({});
        }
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

    /** The service instances with filters ({instStatus: "failed", instProvider: "aws"}). */
    showInstances: function (filters) {
      this.showWith("instances", { instProvider: "", instStatus: "", instPlan: "" }, filters);
    },

    /** The private endpoints with filters ({epStatus: "pendingAcceptance"}). */
    showEndpoints: function (filters) {
      this.showWith("endpoints", { epStatus: "", epInstance: "" }, filters);
    },

    /** The bindings with filters ({bindStatus: "active"}). */
    showBindings: function (filters) {
      this.showWith("bindings", { bindStatus: "", bindInstance: "" }, filters);
    },

    // ── connectivity ──────────────────────────────────────────────────────
    /** The service instances for the select of the endpoint and binding dialogs ([{id, name, status}]). */
    loadInstanceChoices: function () {
      var view = this.getModel("view");
      return session.get(this.serviceUrl() + "ServiceInstances?$orderby=name&$top=500&$select=id,name,status,iaasProvider,suspended",
        this.token()).then(function (r) {
        var choices = r.value || [];
        view.setProperty("/instanceChoices", choices);
        return choices;
      }, function (error) {
        this.showError(error);
        return [];
      }.bind(this));
    },

    /** New private endpoint: for an instance, or with the choice of all instances. */
    openEndpointDialog: function (instance) {
      this.loadInstanceChoices().then(function (choices) {
        var i = instance || choices[0];
        if (!i) {
          this.toast("noInstanceYet");
          return;
        }
        this.openDialog("endpoint", { serviceInstanceId: i.id, serviceInstanceName: i.name });
      }.bind(this));
    },

    /** New binding: for an instance (it needs a ready endpoint), or with the choice of the ready ones. */
    openBindingDialog: function (instance) {
      this.loadInstanceChoices().then(function (choices) {
        var ready = choices.filter(function (c) { return c.status === "ready" && !c.suspended; });
        this.getModel("view").setProperty("/instanceChoices", instance ? choices : ready);
        var i = instance || ready[0];
        if (!i) {
          this.toast("noReadyInstance");
          return;
        }
        this.openDialog("binding", { serviceInstanceId: i.id });
      }.bind(this));
    },

    onNewEndpoint: function () {
      this.openEndpointDialog();
    },

    onNewBinding: function () {
      this.openBindingDialog();
    },

    /** Approve, reject or change the state of an endpoint (Manage); prefilled from the endpoint. */
    openApprove: function (endpoint) {
      if (endpoint.status !== "pendingAcceptance") {
        this.toast("notPending", [endpoint.name]);
        return;
      }
      this.openDialog("approve", { id: endpoint.id, number: endpoint.name, privateIpAddress: endpoint.privateIpAddress || "",
        hostname: endpoint.hostname || "", port: endpoint.port ? String(endpoint.port) : "",
        providerEndpointId: endpoint.providerEndpointId || "" });
    },

    openReject: function (endpoint) {
      if (endpoint.status !== "pendingAcceptance") {
        this.toast("notPending", [endpoint.name]);
        return;
      }
      this.openDialog("reject", { id: endpoint.id, number: endpoint.name });
    },

    /** Change the state of an endpoint: the next states of the domain rule (computed by the backend). */
    openEndpointStatus: function (endpoint) {
      var next = endpoint.nextStatuses ? models.list(endpoint.nextStatuses) : models.nextStatuses(endpoint.status);
      next = next.filter(function (s) { return s !== "approved" && s !== "rejected"; }); // those need their own dialog
      if (!next.length) {
        this.toast("noTransition", [endpoint.name, formatter.enumText.call(this, endpoint.status)]);
        return;
      }
      this.openDialog("endpointStatus", { id: endpoint.id, number: endpoint.name, current: endpoint.status, status: next[0],
        choices: next.map(function (s) { return { key: s }; }) });
    },

    /** Suspend (with a reason) or resume a service instance. */
    openSuspend: function (instance) {
      this.openDialog("suspend", { id: instance.id, number: instance.name });
    },

    resumeInstance: function (instance) {
      return this.invokeAction("ResumeInstance", { id: instance.id }).then(function (row) {
        this.toast("instanceResumed", [row.name || instance.name]);
        return row;
      }.bind(this), this.showError.bind(this));
    },

    /** Revoke a binding: the application loses its credentials. */
    revokeBinding: function (binding) {
      if (binding.status === "revoked") {
        this.toast("alreadyRevoked", [binding.name]);
        return Promise.resolve();
      }
      return this.confirm("confirmRevoke", [binding.name, binding.applicationId]).then(function () {
        return this.invokeAction("RevokeBinding", { id: binding.id }).then(function () {
          this.toast("bindingRevoked", [binding.name]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    /** Resolve the current address of an instance (the one its bindings get). */
    resolveInstance: function (instance) {
      return session.get(this.apiRoot() + "/service-instances/" + encodeURIComponent(instance.id) + "/resolve", this.token());
    },

    /** Show the credentials (JSON) of a binding. */
    showCredentials: function (binding) {
      MessageBox.information(formatter.prettyJson(binding.credentials) || this.text("noCredentials"), {
        title: this.text("credentialsOf", [binding.name]), contentWidth: "32rem"
      });
    },

    // toolbar buttons working on the selected row (customData: table)
    onApproveSelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openApprove(row);
      }
    },

    onRejectSelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openReject(row);
      }
    },

    onEndpointStatusSelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openEndpointStatus(row);
      }
    },

    onRevokeSelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.revokeBinding(row);
      }
    },

    onCredentialsSelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.showCredentials(row);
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
          name: "uim.privatelink.fragment." + def.fragment,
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

    /** Load an entity ("/ServiceInstances('orders-db')") and open its dialog. */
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
      ["maxInstances", "maxBindings", "maxUsers", "port"].forEach(function (name) {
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

    /** MultiComboBox of the role dialog → form text "Read, Bind". */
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
      return (form && form.number) || row.name || row.displayName || row.userId || row.id || "";
    }
  });
});
