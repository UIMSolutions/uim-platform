sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/servicemanager/model/formatter",
  "uim/servicemanager/model/models",
  "uim/servicemanager/model/session",
  "uim/servicemanager/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit,
   * delete, unbound OData actions, bindings and catalog, table filters.
   * The header (search, notifications, help, user menu) is in the App
   * controller.
   */
  return Controller.extend("uim.servicemanager.controller.BaseController", {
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

    /** Entry of a status filter; "" stands for all. */
    stateOrAll: function (value) {
      return value ? formatter.enumText.call(this, value) : this.text("allStates");
    },

    /** "standard (Paid)" */
    planText: function (name, pricing) {
      return pricing ? name + " (" + formatter.enumText.call(this, pricing) + ")" : name || "";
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

    /** Root of the REST API (search, notifications): "/api/v1/service-manager". */
    apiRoot: function () {
      return "/api/v1/service-manager";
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
      this.applyQuery(event.getSource().data("table"), event.getParameter("query"));
    },

    applyQuery: function (tableId, query) {
      this.byId(tableId).getBinding("items").changeParameters({ $search: query ? query : undefined });
    },

    /** Apply the search terms of the view model (set by a search hit) to tables: usersTable ← /query/users. */
    applyQueries: function (tableIds) {
      var view = this.getModel("view");
      var applied = this._queries = this._queries || {};
      tableIds.forEach(function (id) {
        var query = view.getProperty("/query/" + id.replace(/Table$/, "")) || "";
        if (query !== (applied[id] || "")) {
          this.applyQuery(id, query);
        }
        applied[id] = query;
      }.bind(this));
    },

    // ── navigation to objects ─────────────────────────────────────────────
    /**
     * An object of a search hit or a notification: a service instance or a
     * binding opens the page of the instance, everything else its list —
     * searched for the title of a hit.
     */
    openTarget: function (type, id, instanceId, title) {
      var router = this.getRouter();
      var view = this.getModel("view");
      var list = function (route, table, tab) {
        view.setProperty("/query/" + table, title || "");
        router.navTo(route, tab ? { tab: tab } : {});
      };
      switch (type) {
      case "instance":
        router.navTo("instance", { id: id });
        break;
      case "binding":
        if (instanceId) {
          router.navTo("instance", { id: instanceId, tab: "bindings" });
        } else {
          list("bindings", "bindings");
        }
        break;
      case "platform":
        list("platforms", "platforms");
        break;
      case "broker":
        list("brokers", "brokers");
        break;
      case "offering":
        list("catalog", "offerings");
        break;
      case "plan":
        list("catalog", "plans");
        break;
      case "operation":
        this.showList("operations", id ? "" : "failed");
        break;
      case "label":
        list("labels", "labels");
        break;
      case "tenant":
        if (this.getModel("session").getProperty("/isProvider")) {
          list("admin", "tenants", "tenants");
        } else {
          router.navTo("overview"); // the quotas of the own tenant
        }
        break;
      case "user":
        list("admin", "users", "users");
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

    /** A list with a status filter ("" = all): showList("instances", "failed"). */
    showList: function (route, status) {
      this.getModel("view").setProperty("/filter/" + route, status || "");
      this.getRouter().navTo(route);
    },

    // ── services ──────────────────────────────────────────────────────────
    /** Read the choices of the dialog selects: {offerings: "ServiceOfferings?…"} → /choices/offerings. */
    loadChoices: function (queries) {
      var view = this.getModel("view");
      this.setBusy(true);
      return Promise.all(Object.keys(queries).map(function (name) {
        return session.get(this.serviceUrl() + queries[name], this.token()).then(function (r) {
          view.setProperty("/choices/" + name, r.value || []);
        });
      }.bind(this))).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    /** Provision an instance (row: none) or edit one; the plans follow the chosen offering. */
    openInstanceDialog: function (row) {
      var view = this.getModel("view");
      this.loadChoices({
        offerings: "ServiceOfferings?$orderby=name&$select=id,name,status",
        allPlans: "ServicePlans?$orderby=name&$select=id,name,pricing,offeringId",
        platforms: "Platforms?$orderby=name&$select=id,name,status"
      }).then(function () {
        var choices = view.getProperty("/choices");
        choices.offerings = choices.offerings.filter(function (o) { return row || o.status === "available"; });
        choices.platforms = [{ id: "", name: "–" }].concat(choices.platforms.filter(function (p) {
          return row || p.status === "active";
        }));
        if (!choices.offerings.length) {
          this.toast("noOfferings");
          return;
        }
        view.setProperty("/choices", choices);
        this.plansOf(row ? row.offeringId : choices.offerings[0].id);
        if (row) {
          this.editRow("instance", row);
        } else {
          this.openDialog("instance", { offeringId: choices.offerings[0].id, planId: (view.getProperty("/choices/plans")[0] || {}).id });
        }
      }.bind(this)).catch(this.showError.bind(this));
    },

    /** The plans of an offering for the select of the instance dialog. */
    plansOf: function (offeringId) {
      var view = this.getModel("view");
      var plans = view.getProperty("/choices/allPlans").filter(function (p) { return p.offeringId === offeringId; });
      view.setProperty("/choices/plans", plans);
      return plans;
    },

    onOfferingChange: function (event) {
      var plans = this.plansOf(event.getParameter("selectedItem").getKey());
      this.getModel("view").setProperty("/form/instance/planId", plans.length ? plans[0].id : "");
    },

    onNewInstance: function () {
      this.openInstanceDialog();
    },

    /** Bind an application: to an instance, or with the choice of the ready ones. */
    openBindingDialog: function (instance) {
      this.loadChoices({ instances: "ServiceInstances?$orderby=name&$top=200&$select=id,name,status,usable&$filter=status eq 'created'" })
        .then(function () {
          var view = this.getModel("view");
          var ready = view.getProperty("/choices/instances").filter(function (i) { return i.usable; });
          view.setProperty("/choices/instances", ready);
          var target = instance ? ready.filter(function (i) { return i.id === instance.id; })[0] : ready[0];
          if (!target) {
            this.toast(instance ? "instanceNotReady" : "noReadyInstance", [instance ? instance.name : ""]);
            return;
          }
          this.openDialog("binding", { instanceId: target.id });
        }.bind(this)).catch(this.showError.bind(this));
    },

    onNewBinding: function () {
      this.openBindingDialog();
    },

    /** Show the credentials (JSON) of a binding. */
    showCredentials: function (binding) {
      MessageBox.information(formatter.prettyJson(binding.credentials) || this.text("noCredentials"), {
        title: this.text("credentialsOf", [binding.name]), contentWidth: "36rem"
      });
    },

    onCredentials: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.loadEntity("ServiceBindings", row.id).then(this.showCredentials.bind(this), this.showError.bind(this));
      }
    },

    /** The complete entity (lists read only the shown columns). */
    loadEntity: function (set, id) {
      return session.get(this.serviceUrl().replace(/\/$/, "") + models.entityPath(set, encodeURIComponent(id)), this.token());
    },

    /** Dashboards are links of the brokers: only http(s) opens. */
    onOpenDashboard: function (event) {
      var url = event.getSource().getText();
      if (/^https?:\/\//i.test(url)) {
        window.open(url, "_blank", "noopener");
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
          name: "uim.servicemanager.fragment." + def.fragment,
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

    /** Load an entity ("/Users('ada')") and open its dialog. */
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
      ["maxInstances", "maxBindings", "maxUsers"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = row[name] ? String(row[name]) : "";
        }
      });
      form.edit = true;
      this.openDialog(dialog, form);
    },

    /** MultiComboBox of the user dialog → form text "Viewer, Developer". */
    onUserRoles: function (event) {
      this.getModel("view").setProperty("/form/user/roles", event.getSource().getSelectedKeys().join(", "));
    },

    /** MultiComboBox of the role dialog → form text "Read, Write". */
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
        this.onCloseDialog();
        if (def.action) {
          this.toast(def.doneText, [this.rowName(result || {}, form), this.formatter.enumText.call(this, (result || {}).status)]);
        } else {
          this.toast(form.edit ? "saved" : "created");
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

    /** DELETE an entity directly (without an OData context). */
    removeEntity: function (set, key) {
      return session.remove(this.serviceUrl(), models.entityPath(set, key), this.token());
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
      return (form && form.number) || row.name || row.displayName || row.key || row.description || row.id || "";
    }
  });
});
