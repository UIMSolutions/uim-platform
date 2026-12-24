sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/situationautomation/model/formatter",
  "uim/situationautomation/model/models",
  "uim/situationautomation/model/session",
  "uim/situationautomation/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit,
   * delete, unbound OData actions, the processing of situations (assign,
   * resolve, escalate, dismiss, change the state), templates, rules and
   * table filters.
   * The header (search, notifications, help, user menu) is in the App
   * controller.
   */
  return Controller.extend("uim.situationautomation.controller.BaseController", {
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

    /** Example of a target for the type chosen in the action dialog. */
    targetHint: function (actionType) {
      return models.targetHint(actionType);
    },

    /** Whether the operator chosen in the rule dialog compares with a value. */
    needsValue: function (operator) {
      return models.needsValue(operator);
    },

    /** Whether a situation is open for processing (not resolved or dismissed). */
    isOpen: function (status) {
      return !!status && !models.isClosed(status);
    },

    // OData V4 hands expression bindings formatted values ("No" for false): formatters get the raw ones
    /** Yes / No of a boolean. */
    yesNo: function (value) {
      return this.text(formatter.bool(value) ? "yes" : "no");
    },

    yesNoState: function (value) {
      return formatter.bool(value) ? "Success" : "None";
    },

    /** The robot of rules that resolve automatically. */
    autoIcon: function (value) {
      return formatter.bool(value) ? "sap-icon://robot" : "";
    },

    /** The processor of a situation, "unassigned" if there is none. */
    processorText: function (user) {
      return user || this.text("unassigned");
    },

    /** "PurchaseOrder 4500001234" */
    joinSpace: function () {
      return Array.prototype.filter.call(arguments, Boolean).join(" ");
    },

    /** "PurchaseOrder · S4H-100" */
    joinDot: function () {
      return Array.prototype.filter.call(arguments, Boolean).join(" · ");
    },

    /** "Shift small delays → Update delivery date" */
    joinArrow: function () {
      return Array.prototype.filter.call(arguments, Boolean).join(" → ");
    },

    isDraft: function (status) {
      return status === "draft";
    },

    isInactive: function (status) {
      return status === "inactive";
    },

    /** Activate is offered for drafts and inactive templates, deactivate for active ones (Manage). */
    canActivate: function (canManage, status) {
      return formatter.bool(canManage) && !!status && status !== "active";
    },

    canDeactivate: function (canManage, status) {
      return formatter.bool(canManage) && status === "active";
    },

    /** Open situations of a template stand out. */
    openState: function (count) {
      return (formatter.num(count) || 0) > 0 ? "Warning" : "None";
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

    /** Root of the REST API (search, notifications): "/api/v1/situation-automation". */
    apiRoot: function () {
      return "/api/v1/situation-automation";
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

    /** IconTabBar selection → URL with the other arguments of the route ({id} of the template page); keeps the history clean. */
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
     * An object of a search hit or a notification: situation template (its
     * page), situation (the list, filtered to the open ones for a summary),
     * action and rule (their lists), tenant, user, role and the audit log
     * (admin tabs). situationTemplateId: the template of a situation or rule.
     */
    openTarget: function (type, id, situationTemplateId) {
      var router = this.getRouter();
      var view = this.getModel("view");
      switch (type) {
      case "template":
        router.navTo("template", { id: id });
        break;
      case "situation":
        if (situationTemplateId) {
          router.navTo("template", { id: situationTemplateId, tab: "situations" });
        } else {
          this.showSituations(id ? {} : { sitStatus: "open" });
        }
        break;
      case "rule":
        if (situationTemplateId) {
          router.navTo("template", { id: situationTemplateId, tab: "rules" });
        } else {
          this.showRules({});
        }
        break;
      case "action":
        this.showActions({});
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

    /** The situations with filters ({sitStatus: "open", sitOverdue: "true"}). */
    showSituations: function (filters) {
      this.showWith("situations", { sitStatus: "", sitSeverity: "", sitTemplate: "", sitAssigned: "", sitResolution: "",
        sitOverdue: "" }, filters);
    },

    /** The situation templates with filters ({tplStatus: "draft"}). */
    showTemplates: function (filters) {
      this.showWith("templates", { tplCategory: "", tplSeverity: "", tplStatus: "" }, filters);
    },

    /** The actions with filters ({actStatus: "active"}). */
    showActions: function (filters) {
      this.showWith("actions", { actType: "", actStatus: "" }, filters);
    },

    /** The automation rules with filters ({ruleStatus: "active"}). */
    showRules: function (filters) {
      this.showWith("rules", { ruleStatus: "", ruleTemplate: "", ruleAction: "" }, filters);
    },

    // ── automation ────────────────────────────────────────────────────────
    /** The templates for the selects of the situation and rule dialogs ([{id, name, status, severity}]). */
    loadTemplateChoices: function (activeOnly) {
      var view = this.getModel("view");
      return session.get(this.serviceUrl() + "SituationTemplates?$orderby=name&$top=500&$select=id,name,status,severity",
        this.token()).then(function (r) {
        var choices = (r.value || []).filter(function (c) { return !activeOnly || c.status === "active"; });
        view.setProperty("/templateChoices", choices);
        return choices;
      }, function (error) {
        this.showError(error);
        return [];
      }.bind(this));
    },

    /** The actions for the selects of the rule and resolve dialogs ([{id, name, actionType, status}]). */
    loadActionChoices: function (activeOnly) {
      var view = this.getModel("view");
      return session.get(this.serviceUrl() + "SituationActions?$orderby=name&$top=500&$select=id,name,actionType,status",
        this.token()).then(function (r) {
        var choices = (r.value || []).filter(function (c) { return !activeOnly || c.status === "active"; });
        view.setProperty("/actionChoices", choices);
        return choices;
      }, function (error) {
        this.showError(error);
        return [];
      }.bind(this));
    },

    /** New situation: of a template (it must be active), or with the choice of the active templates. */
    openSituationDialog: function (template) {
      if (template && template.status !== "active") {
        this.toast("templateNotActive", [template.name]);
        return;
      }
      this.loadTemplateChoices(true).then(function (choices) {
        var t = template || choices[0];
        if (!t) {
          this.toast("noActiveTemplate");
          return;
        }
        this.openDialog("situation", { situationTemplateId: t.id, situationTemplateName: t.name });
      }.bind(this));
    },

    /** New rule: of a template, or with the choice of all templates; the action is chosen in the dialog. */
    openRuleDialog: function (template) {
      Promise.all([this.loadTemplateChoices(false), this.loadActionChoices(false)]).then(function (r) {
        var t = template || r[0][0];
        if (!t) {
          this.toast("noTemplateYet");
          return;
        }
        var active = r[1].filter(function (a) { return a.status === "active"; });
        if (!active.length) {
          this.toast("noActiveAction");
          return;
        }
        this.openDialog("rule", { situationTemplateId: t.id, situationTemplateName: t.name, actionId: active[0].id });
      }.bind(this));
    },

    /** Edit a rule: the actions are needed for its select. */
    onEditRule: function (event) {
      var context = this.selected(event.getSource().data("table"));
      if (context) {
        this.loadActionChoices(false).then(function () {
          this.editEntity("rule", context.getPath());
        }.bind(this));
      }
    },

    onNewSituation: function () {
      this.openSituationDialog();
    },

    onNewRule: function () {
      this.openRuleDialog();
    },

    /** Activate a template (situations can be raised) or deactivate it (no new situations, the open ones stay). */
    activateTemplate: function (template) {
      return this.invokeAction("ActivateTemplate", { id: template.id }).then(function (row) {
        this.toast("templateActivated", [row.name || template.name]);
        return row;
      }.bind(this), this.showError.bind(this));
    },

    deactivateTemplate: function (template) {
      return this.confirm("confirmDeactivate", [template.name]).then(function () {
        return this.invokeAction("DeactivateTemplate", { id: template.id }).then(function (row) {
          this.toast("templateDeactivated", [row.name || template.name]);
          return row;
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    /** Closed situations are read-only: a toast instead of the dialog. */
    checkOpen: function (situation) {
      if (models.isClosed(situation.status)) {
        this.toast("situationClosed", [situation.name, formatter.enumText.call(this, situation.status)]);
        return false;
      }
      return true;
    },

    /** Assign a processor (empty: unassign); the current user is proposed for unassigned situations. */
    openAssign: function (situation) {
      if (this.checkOpen(situation)) {
        this.openDialog("assign", { id: situation.id, number: situation.name,
          user: situation.assignedTo || this.getModel("session").getProperty("/user") || "" });
      }
    },

    /** Resolve, optionally by running an action (the active ones). */
    openResolve: function (situation) {
      if (!this.checkOpen(situation)) {
        return;
      }
      this.loadActionChoices(true).then(function (choices) {
        this.getModel("view").setProperty("/actionChoices", [{ id: "", name: this.text("noAction") }].concat(choices));
        this.openDialog("resolve", { id: situation.id, number: situation.name });
      }.bind(this));
    },

    openEscalate: function (situation) {
      if (situation.status === "escalated") {
        this.toast("alreadyEscalated", [situation.name]);
      } else if (this.checkOpen(situation)) {
        this.openDialog("escalate", { id: situation.id, number: situation.name });
      }
    },

    openDismiss: function (situation) {
      if (this.checkOpen(situation)) {
        this.openDialog("dismiss", { id: situation.id, number: situation.name });
      }
    },

    /** Change the state of a situation: the next states of the domain rule (computed by the backend), reopen included. */
    openSituationStatus: function (situation) {
      var next = situation.nextStatuses ? models.list(situation.nextStatuses) : models.nextStatuses(situation.status);
      if (!next.length) {
        this.toast("noTransition", [situation.name, formatter.enumText.call(this, situation.status)]);
        return;
      }
      this.openDialog("situationStatus", { id: situation.id, number: situation.name, current: situation.status,
        status: next[0], choices: next.map(function (s) { return { key: s }; }) });
    },

    /** Run the automation rules of the template again (after the context data or the rules changed). */
    applyRules: function (situation) {
      if (!this.checkOpen(situation)) {
        return Promise.resolve();
      }
      return this.invokeAction("ApplyRules", { id: situation.id }).then(function (row) {
        this.toast(row.ruleName ? "rulesApplied" : "noRuleMatched", [row.name || situation.name, row.ruleName || "",
          formatter.enumText.call(this, row.status)]);
        return row;
      }.bind(this), this.showError.bind(this));
    },

    /** Show the context data (JSON) of a situation. */
    showContext: function (situation) {
      MessageBox.information(formatter.prettyJson(situation.contextData) || this.text("noContextData"), {
        title: this.text("contextOf", [situation.name]), contentWidth: "32rem"
      });
    },

    // toolbar buttons working on the selected situation (customData: table)
    selectedRun: function (event, method) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this[method](row);
      }
    },

    onAssignSelected: function (event) {
      this.selectedRun(event, "openAssign");
    },

    onResolveSelected: function (event) {
      this.selectedRun(event, "openResolve");
    },

    onEscalateSelected: function (event) {
      this.selectedRun(event, "openEscalate");
    },

    onDismissSelected: function (event) {
      this.selectedRun(event, "openDismiss");
    },

    onSituationStatusSelected: function (event) {
      this.selectedRun(event, "openSituationStatus");
    },

    onApplyRulesSelected: function (event) {
      this.selectedRun(event, "applyRules");
    },

    onContextSelected: function (event) {
      this.selectedRun(event, "showContext");
    },

    onActivateSelected: function (event) {
      this.selectedRun(event, "activateTemplate");
    },

    onDeactivateSelected: function (event) {
      this.selectedRun(event, "deactivateTemplate");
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
          name: "uim.situationautomation.fragment." + def.fragment,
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

    /** Load an entity ("/SituationTemplates('late-delivery')") and open its dialog. */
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
      ["maxTemplates", "maxRules", "maxUsers", "resolutionHours", "priority"].forEach(function (name) {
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

    /** MultiComboBox of the user dialog → form text "Viewer, SituationProcessor". */
    onUserRoles: function (event) {
      this.getModel("view").setProperty("/form/user/roles", event.getSource().getSelectedKeys().join(", "));
    },

    /** MultiComboBox of the role dialog → form text "Read, Process". */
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
