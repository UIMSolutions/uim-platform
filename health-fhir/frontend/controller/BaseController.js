sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/healthfhir/model/formatter",
  "uim/healthfhir/model/models",
  "uim/healthfhir/model/session",
  "uim/healthfhir/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /** Tab of the patient page and of the records page per type of a clinical resource. */
  var RECORD_TABS = { encounter: "encounters", condition: "conditions", observation: "observations",
    medicationRequest: "prescriptions" };
  /** Tab of the master data page per type. */
  var MASTER_TABS = { practitioner: "practitioners", organization: "organizations", medication: "medications" };
  var SUGGESTIONS = 10;

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit
   * with references picked from suggestions, delete, unbound OData
   * actions, the FHIR JSON of a resource and table filters. The header
   * (search, notifications, help, user menu) is in the App controller.
   */
  return Controller.extend("uim.healthfhir.controller.BaseController", {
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

    /** Binding formatter: an i18n pattern with the other parts as {0}, {1} … ("{0} patients"). */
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

    /** Encounter classes (v3 ActCode: "AMB") have their own texts (HH is home health, not "critically high"). */
    classText: function (value) {
      return this.prefixedText("class_", value);
    },

    /** Interpretations (v3 ObservationInterpretation: "HH" critically high). */
    interpretationText: function (value) {
      return this.prefixedText("interpretation_", value);
    },

    prefixedText: function (prefix, value) {
      if (!value) {
        return "";
      }
      var bundle = this.getOwnerComponent().getModel("i18n").getResourceBundle();
      return bundle.hasText(prefix + value) ? bundle.getText(prefix + value) : String(value);
    },

    /** Entries of the filter selects: "" → "All states", a value → its text. */
    choiceText: function (key, allText) {
      return key ? this.enumText(key) : allText;
    },

    classChoice: function (key, allText) {
      return key ? this.classText(key) : allText;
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

    /** Root of the REST API (search, notifications): "/api/v1/health-fhir". */
    apiRoot: function () {
      return "/api/v1/health-fhir";
    },

    /** Root of the FHIR R4 REST API (same origin; the approuter forwards it). */
    fhirRoot: function () {
      return "/fhir/R4";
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

    // ── list filters ────────────────────────────────────────────────────────
    /** Filters of the page itself (override: the patient page filters by its patient). */
    baseFilters: function () {
      return [];
    },

    /**
     * Filter a table by the selects and the toggle of its toolbar (view model
     * properties, see models.TABLE_FILTERS) and resume it.
     */
    filterTable: function (tableId) {
      var view = this.getModel("view");
      var def = models.TABLE_FILTERS[tableId] || { values: {} };
      var values = {};
      Object.keys(def.values).forEach(function (property) {
        values[def.values[property]] = view.getProperty("/" + property);
      });
      var filters = this.baseFilters(tableId).concat(this.eqFilters(values));
      if (def.flag && view.getProperty("/" + def.flag)) {
        filters.push(new Filter(models.FLAGS[def.flag], FilterOperator.EQ, true));
      }
      this.applyFilters(tableId, filters);
    },

    /** A select or toggle in the toolbar of a table changed. */
    onFilter: function (event) {
      var control = event.getSource();
      while (control && !control.isA("sap.m.Table")) {
        control = control.getParent();
      }
      if (control) {
        this.filterTable(this.getView().getLocalId(control.getId()));
      }
    },

    // ── navigation to objects ─────────────────────────────────────────────
    /**
     * An object of a search hit or a notification: patient (its page), a
     * record (the tab of its patient, else the records page), master data
     * (its tab), tenant, user, role and the audit log (admin tabs).
     */
    openTarget: function (type, id, patientId) {
      var router = this.getRouter();
      var view = this.getModel("view");
      switch (type) {
      case "patient":
        router.navTo("patient", { id: id });
        break;
      case "encounter":
      case "condition":
      case "observation":
      case "medicationRequest":
        if (patientId) {
          router.navTo("patient", { id: patientId, tab: RECORD_TABS[type] });
        } else {
          router.navTo("records", { tab: RECORD_TABS[type] });
        }
        break;
      case "practitioner":
      case "organization":
      case "medication":
        router.navTo("masterdata", { tab: MASTER_TABS[type] });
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

    /** Set view model filters (defaults for the rest) and open a page (with tab). */
    showWith: function (route, tab, filters) {
      var view = this.getModel("view");
      Object.keys(models.FILTERS).forEach(function (k) { view.setProperty("/" + k, ""); });
      Object.keys(models.FLAGS).forEach(function (k) { view.setProperty("/" + k, false); });
      Object.keys(filters || {}).forEach(function (path) { view.setProperty("/" + path, filters[path]); });
      this.getRouter().navTo(route, tab ? { tab: tab } : {});
    },

    /** The patient of a row (link in the records lists). */
    onOpenPatient: function (event) {
      var row = event.getSource().getBindingContext().getObject();
      this.getRouter().navTo("patient", { id: row.patientId });
    },

    // ── FHIR JSON ───────────────────────────────────────────────────────────
    /** The FHIR resource of the selected row (customData: table, set), as the backend keeps it. */
    onShowJson: function (event) {
      var source = event.getSource();
      var row = this.selectedObject(source.data("table"));
      if (!row) {
        return;
      }
      this.setBusy(true);
      session.get(this.serviceUrl().replace(/\/$/, "") + models.entityPath(source.data("set"), row.id) +
        "?$select=id,displayName,content", this.token()).then(function (r) {
        this.showJson(r.displayName || r.id, r.content);
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    showJson: function (title, content) {
      var view = this.getModel("view");
      view.setProperty("/json", { title: title, text: formatter.prettyJson(content) });
      this._jsonDialog = this._jsonDialog || Fragment.load({ id: this.getView().getId(),
        name: "uim.healthfhir.fragment.JsonDialog", controller: { onCloseDialog: function () {
          this._jsonDialog.then(function (d) { d.close(); });
        }.bind(this) } }).then(function (dialog) {
        this.getView().addDependent(dialog);
        return dialog;
      }.bind(this));
      this._jsonDialog.then(function (dialog) { dialog.open(); });
    },

    /** Download a file of the service with the session's token. */
    download: function (url, fileName) {
      var headers = { "Accept": "application/fhir+json" };
      if (this.token()) {
        headers.Authorization = "Bearer " + this.token();
      }
      headers["Accept-Language"] = this.getModel("session").getProperty("/language") || "en";
      this.setBusy(true);
      return fetch(url, { headers: headers })
        .then(function (response) {
          if (!response.ok) {
            return response.json().catch(function () { return {}; }).then(function (body) {
              var issue = body.issue && body.issue[0];
              var error = new Error((issue && issue.diagnostics) || (body.error && body.error.message) || response.statusText);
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

    // ── references in dialogs ───────────────────────────────────────────────
    /** Suggestions of a reference field (customData: set) from the backend ($search). */
    onSuggestReference: function (event) {
      var source = event.getSource();
      var term = (event.getParameter("suggestValue") || "").trim();
      var view = this.getModel("view");
      var request = this._suggestRequest = (this._suggestRequest || 0) + 1;
      var url = this.serviceUrl() + source.data("set") + "?$top=" + SUGGESTIONS + "&$select=id,displayName" +
        (term ? "&$search=" + encodeURIComponent(term) : "");
      session.get(url, this.token()).then(function (r) {
        if (request === this._suggestRequest) {
          view.setProperty("/suggestions", r.value || []); // the Input opens its suggestions on new items
        }
      }.bind(this), function () {
        view.setProperty("/suggestions", []);
      });
    },

    /** A suggestion was chosen: its id is sent, its name shown. */
    onReferenceSelected: function (event) {
      var source = event.getSource();
      var item = event.getParameter("selectedItem");
      if (!item) {
        return;
      }
      var base = "/form/" + this._current + "/" + source.data("field");
      var view = this.getModel("view");
      view.setProperty(base + "Id", item.getKey());
      view.setProperty(base + "Name", item.getText());
      view.setProperty(base + "Picked", item.getText());
      source.setValueState("None");
    },

    /** Typed text that is no chosen suggestion is not a reference; empty clears it. */
    onReferenceChange: function (event) {
      var source = event.getSource();
      var base = "/form/" + this._current + "/" + source.data("field");
      var view = this.getModel("view");
      var value = (source.getValue() || "").trim();
      if (!value) {
        view.setProperty(base + "Id", "");
        view.setProperty(base + "Picked", "");
        source.setValueState("None");
      } else if (value !== view.getProperty(base + "Picked")) {
        view.setProperty(base + "Id", "");
        source.setValueState("Error");
        source.setValueStateText(this.text("referenceInvalid"));
      }
    },

    /** DatePicker / DateTimePicker: mark a value that is no date. */
    onDateChange: function (event) {
      var valid = event.getParameter("valid") !== false;
      event.getSource().setValueState(valid ? "None" : "Error");
      event.getSource().setValueStateText(valid ? "" : this.text("invalidDate"));
    },

    /** The encounters of a patient for the encounter select of the record dialogs (newest first). */
    loadEncounterChoices: function (patientId, currentId) {
      var view = this.getModel("view");
      view.setProperty("/encounterChoices", [{ id: "", displayName: "" }]);
      if (!patientId) {
        return Promise.resolve();
      }
      var filter = "patientId eq '" + String(patientId).replace(/'/g, "''") + "'";
      return session.get(this.serviceUrl() + "Encounters?$orderby=startsAt desc&$top=100&$select=id,displayName,startsAt" +
        "&$filter=" + encodeURIComponent(filter), this.token()).then(function (r) {
        var rows = r.value || [];
        if (currentId && !rows.some(function (e) { return e.id === currentId; })) {
          rows.push({ id: currentId, displayName: currentId });
        }
        view.setProperty("/encounterChoices", [{ id: "", displayName: "" }].concat(rows.map(function (e) {
          return { id: e.id, displayName: e.displayName + (e.startsAt ? " · " + formatter.fhirDate(e.startsAt) : "") };
        })));
      }, this.showError.bind(this));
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
          name: "uim.healthfhir.fragment." + def.fragment,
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

    /** Load an entity ("/Patients('erika')") and open its dialog. */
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
     * keeps the stored value). References keep their name as the picked one.
     */
    editRow: function (dialog, row) {
      var form = models.emptyForms()[dialog];
      (DIALOGS[dialog].refs || []).forEach(function (r) {
        form[r + "Picked"] = row[r + "Name"] || "";
      });
      if (form.encounterId !== undefined) {
        this.loadEncounterChoices(row.patientId, row.encounterId);
      }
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
      ["maxPatients", "maxRecords", "maxUsers"].forEach(function (name) {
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

    /** MultiComboBox of the user dialog → form text "Viewer, Clinician". */
    onUserRoles: function (event) {
      this.getModel("view").setProperty("/form/user/roles", event.getSource().getSelectedKeys().join(", "));
    },

    /** MultiComboBox of the role dialog → form text "Read, Write". */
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
      var dangling = (DIALOGS[key].refs || []).filter(function (r) { return form[r + "Name"] && !form[r + "Id"]; })[0];
      if (dangling) {
        this.toast("referenceInvalid");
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
