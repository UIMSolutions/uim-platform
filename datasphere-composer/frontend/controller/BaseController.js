sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/datasphere/composer/model/formatter",
  "uim/datasphere/composer/model/models",
  "uim/datasphere/composer/model/session",
  "uim/datasphere/composer/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit
   * with checked JSON fields, delete, unbound OData actions, composition
   * runs (check, start), record ingestion and table filters. The header
   * (search, notifications, help, user menu) is in the App controller.
   */
  return Controller.extend("uim.datasphere.composer.controller.BaseController", {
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

    /** A profile attribute in the UI language ("postalCode" → "Postal code"). */
    attributeText: function (name) {
      return name ? this.text("attr_" + name) : "";
    },

    /** "Data product · bp" → the object of a finding. */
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

    /** Root of the REST API (search, notifications, check): "/api/v1/datasphere-composer". */
    apiRoot: function () {
      return "/api/v1/datasphere-composer";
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
     * An object of a search hit, a finding or a notification: provider,
     * data product (its page; its source configuration and mappings on
     * the configuration tab), rule, run, profile (their pages), tenant,
     * user, role and the audit log (admin tabs).
     */
    openTarget: function (type, id, parentId) {
      var router = this.getRouter();
      var view = this.getModel("view");
      switch (type) {
      case "provider":
        this.showWith("providers", { providerStatus: "", providerType: "" });
        break;
      case "product":
      case "record":
        if (id) {
          router.navTo("product", { id: id, tab: type === "record" ? "records" : undefined });
        } else {
          router.navTo("products");
        }
        break;
      case "config":
      case "mapping":
        if (parentId) {
          router.navTo("product", { id: parentId, tab: "config" });
        } else if (type === "config" && id) {
          this.openConfigProduct(id);
        } else {
          router.navTo("products");
        }
        break;
      case "rule":
        this.showWith("rules", { ruleModel: "", ruleActive: "" });
        break;
      case "run":
        if (id) {
          router.navTo("run", { id: id });
        } else {
          this.showWith("runs", { runStatus: "" });
        }
        break;
      case "profile":
        if (id) {
          router.navTo("profile", { id: id });
        } else {
          router.navTo("profiles");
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

    /** A source configuration without its data product: look it up, then open the configuration tab. */
    openConfigProduct: function (configId) {
      session.get(this.serviceUrl() + "Configs('" + encodeURIComponent(configId.replace(/'/g, "''")) + "')?$select=dataProductId",
        this.token()).then(function (c) {
        this.getRouter().navTo("product", { id: c.dataProductId, tab: "config" });
      }.bind(this), function () {
        this.getRouter().navTo("products");
      }.bind(this));
    },

    /** Set view model filters (defaults for the rest) and open a page. */
    showWith: function (route, defaults, filters) {
      var view = this.getModel("view");
      var values = Object.assign({}, defaults, filters || {});
      Object.keys(values).forEach(function (path) { view.setProperty("/" + path, values[path]); });
      this.getRouter().navTo(route);
    },

    /** Default filters of the list pages (KPIs and notifications set some of them). */
    FILTERS: {
      providers: { providerStatus: "", providerType: "" },
      products: { productProvider: "", productStatus: "", productEnabled: "" },
      rules: { ruleModel: "", ruleActive: "" },
      runs: { runStatus: "" },
      profiles: { profileMerged: "" }
    },

    /** A list page with filters ({runStatus: "failed"}). */
    showList: function (route, filters) {
      this.showWith(route, this.FILTERS[route] || {}, filters);
    },

    /** "true" / "false" of a filter select → a Boolean filter value ("" = all). */
    boolFilter: function (value) {
      return value === "true" ? true : value === "false" ? false : "";
    },

    // ── composition ───────────────────────────────────────────────────────
    /** Start a run: the dialog with the enabled data products (all of them when none is chosen). */
    openRunDialog: function (productIds) {
      this.loadProductChoices().then(function () {
        this.openDialog("run", { dataProductIds: (productIds || []).join(", ") });
      }.bind(this));
    },

    onOpenRun: function () {
      this.openRunDialog();
    },

    /** The data products for the selects of the dialogs (run, ingest, config). */
    loadProductChoices: function () {
      var view = this.getModel("view");
      return session.get(this.serviceUrl() + "Products?$orderby=name&$top=500&$select=id,name,providerName,enabled,recordCount",
        this.token()).then(function (r) {
        view.setProperty("/productChoices", r.value || []);
        return r.value || [];
      }, function (error) {
        this.showError(error);
        return [];
      }.bind(this));
    },

    /** MultiComboBox of the run dialog → form text "bp, accounts". */
    onRunProducts: function (event) {
      this.getModel("view").setProperty("/form/run/dataProductIds", event.getSource().getSelectedKeys().join(", "));
    },

    /** Result of the run dialog: message and the run page. */
    showRun: function (run) {
      this.toast(run.status === "completed" ? "runCompleted" : "runFailed",
        [run.name, run.createdProfiles, run.mergedProfiles, run.errors]);
      this.getRouter().navTo("run", { id: run.id });
    },

    /** Check the composition (all enabled data products, or the given ones); resolves with the result. */
    checkComposition: function (productIds) {
      var view = this.getModel("view");
      this.setBusy(true);
      var query = productIds && productIds.length ? "?dataProductIds=" + encodeURIComponent(productIds.join(",")) : "";
      return session.get(this.apiRoot() + "/check" + query, this.token()).then(function (r) {
        var check = { done: true, valid: !!r.valid, errors: r.errors || 0, warnings: r.warnings || 0,
          findings: models.jsonList(r.findings) };
        view.setProperty("/check", check);
        return check;
      }, function (error) {
        this.showError(error);
        return null;
      }.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    /** A finding opens its object (and closes the check dialog). */
    onFindingPress: function (event) {
      var f = event.getSource().getBindingContext("view").getObject();
      this.onCloseCheck();
      this.openTarget(f.objectType, f.objectId, f.parentId);
    },

    /** Load a dialog fragment once (kept in this[field]) and open it. */
    fragmentDialog: function (field, name) {
      if (!this[field]) {
        this[field] = Fragment.load({ id: this.getView().getId(), name: "uim.datasphere.composer.fragment." + name, controller: this })
          .then(function (dialog) {
            this.getView().addDependent(dialog);
            return dialog;
          }.bind(this));
      }
      return this[field].then(function (dialog) {
        dialog.open();
        return dialog;
      });
    },

    /** Show the result of the composition check in a dialog. */
    showCheck: function (productIds) {
      return this.checkComposition(productIds).then(function (check) {
        if (check) {
          this.fragmentDialog("_checkDialog", "CheckDialog");
        }
      }.bind(this));
    },

    onCloseCheck: function () {
      if (this._checkDialog) {
        this._checkDialog.then(function (dialog) { dialog.close(); });
      }
    },

    /** Ingest records into a data product (a JSON list of objects). */
    openIngestDialog: function (productId) {
      this.loadProductChoices().then(function () {
        this.openDialog("ingest", { dataProductId: productId || "" });
      }.bind(this));
    },

    /** Read a JSON file of records into the ingest dialog. */
    onChooseRecordsFile: function () {
      var input = document.createElement("input");
      input.type = "file";
      input.accept = ".json,application/json";
      input.addEventListener("change", function () {
        var file = input.files && input.files[0];
        if (!file) {
          return;
        }
        file.text().then(function (text) {
          var view = this.getModel("view");
          view.setProperty("/form/ingest/records", models.isJson(text) ? formatter.prettyJson(text.trim()) : text);
          if (!models.isJson(text)) {
            this.toast("invalidJson");
          }
        }.bind(this));
      }.bind(this));
      input.click();
    },

    showIngested: function (result, form) {
      this.toast("ingested", [result.records, form.dataProductId]);
      this.refreshAll();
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

    /** Rows of the schema editor of the data product dialog. */
    onAddAttribute: function () {
      var view = this.getModel("view");
      view.setProperty("/form/product/schemaRows",
        view.getProperty("/form/product/schemaRows").concat([{ name: "", dataType: "string", required: false, description: "" }]));
    },

    onRemoveAttribute: function (event) {
      var view = this.getModel("view");
      var row = event.getSource().getBindingContext("view").getObject();
      view.setProperty("/form/product/schemaRows",
        view.getProperty("/form/product/schemaRows").filter(function (r) { return r !== row; }));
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
          name: "uim.datasphere.composer.fragment." + def.fragment,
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

    /** Load an entity ("/Products('bp')") and open its dialog. */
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
      ["maxDataProducts", "maxRunsPerDay", "maxUsers", "priority", "matchThreshold", "sortOrder"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = row[name] || row[name] === 0 ? String(row[name]) : "";
        }
      });
      if (form.delimiter !== undefined) {
        form.delimiter = row.delimiter === undefined || row.delimiter === null ? " " : row.delimiter; // a space is a value
      }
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

    /** MultiComboBox of the user dialog → form text "Viewer, Operator". */
    onUserRoles: function (event) {
      this.getModel("view").setProperty("/form/user/roles", event.getSource().getSelectedKeys().join(", "));
    },

    /** MultiComboBox of the role dialog → form text "Read, Compose". */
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
