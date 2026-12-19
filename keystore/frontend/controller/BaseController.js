sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/keystore/model/formatter",
  "uim/keystore/model/models",
  "uim/keystore/model/session",
  "uim/keystore/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit,
   * delete, unbound OData actions, the keystore lookup, downloads, stored
   * passwords, reading uploaded files and table filters. The
   * header (search, notifications, help, user menu) is in the App controller.
   */
  return Controller.extend("uim.keystore.controller.BaseController", {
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

    /** "erp-truststore.jks (t/shop)" in the selects of keystores. */
    keystoreText: function (name, owner) {
      return owner ? name + " (" + owner + ")" : name;
    },

    /** "Account t", "Application t/shop" … for a level and its owner. */
    ownerText: function (level, owner) {
      return level ? formatter.enumText.call(this, level) + (owner ? ": " + owner : "") : owner || "";
    },

    /** Are the application / subscription fields of a level shown? */
    hasApplication: function (level) {
      return level === "application" || level === "subscription";
    },

    hasSubscription: function (level) {
      return level === "subscription";
    },

    /** Binary keystore formats carry a password; PEM may (encrypted keys). */
    isBinaryFormat: function (format) {
      return models.isBinary(format);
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

    /** Root of the REST API (search, notifications, file downloads): "/api/v1/keystore". */
    apiRoot: function () {
      return "/api/v1/keystore";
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
     * An object of a search hit or a notification: keystore (its page),
     * key entry (the page of its keystore, tab entries), stored password,
     * tenant, user, role and the audit log (admin tabs).
     */
    openTarget: function (type, id, parentId) {
      var router = this.getRouter();
      var view = this.getModel("view");
      switch (type) {
      case "keystore":
        router.navTo("keystore", { id: id });
        break;
      case "entry":
        if (parentId) {
          view.setProperty("/focusEntry", id);
          router.navTo("keystore", { id: parentId, tab: "entries" });
        } else {
          this.showEntries({ focusEntry: id });
        }
        break;
      case "password":
      case "keyPassword":
        this.showPasswords({ focusPassword: id });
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

    /** The keystores page with filters ({ksStatus: "disabled", ksLevel: "application"}). */
    showKeystores: function (filters) {
      this.showWith("keystores", { ksFormat: "", ksLevel: "", ksStatus: "", ksValidity: "" }, filters);
    },

    /** All key entries with filters ({entryValidity: "expiring"}). */
    showEntries: function (filters) {
      this.showWith("entries", { entryKeystore: "", entryType: "", entryValidity: "", focusEntry: "" }, filters);
    },

    /** The stored passwords with filters ({pwKeystore: "erp"}). */
    showPasswords: function (filters) {
      this.showWith("passwords", { pwKeystore: "", focusPassword: "" }, filters);
    },

    // ── lookup, download, stored passwords, files ─────────────────────────
    /** The lookup (Lookup): the dialog stays open and shows what an application would receive. */
    openLookup: function (prefill) {
      this.getModel("view").setProperty("/lookup", null);
      return this.openDialog("lookup", prefill || {});
    },

    onOpenLookup: function () {
      this.openLookup({});
    },

    /** Lookup of the selected keystore with its own owner (customData: table). */
    onLookupSelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openLookup(this.lookupPrefill(row));
      }
    },

    /** The lookup parameters that find a keystore row on its own level. */
    lookupPrefill: function (row) {
      return { name: row.name, accountId: row.accountId || "", applicationId: row.applicationId || "",
        subscriptionId: row.subscriptionId || "" };
    },

    /** Result of ResolveKeystore / DownloadKeystore → view model /lookup (the JSON texts parsed). */
    showLookup: function (result) {
      this.getModel("view").setProperty("/lookup", this.parseLookup(result));
    },

    parseLookup: function (r) {
      var parse = function (text, fallback) {
        try {
          return typeof text === "string" ? JSON.parse(text) : text || fallback;
        } catch (e) {
          return fallback;
        }
      };
      var entries = parse(r.entries, []);
      return {
        id: r.id,
        name: r.name,
        format: r.format,
        level: r.level,
        owner: r.owner,
        fingerprint: r.fingerprint,
        sizeBytes: r.sizeBytes,
        // the preview shows that the password arrives, not the password itself
        password: r.password ? "••••••••" : "",
        hasPassword: !!r.password,
        trace: r.trace || "",
        resolution: parse(r.resolution, []).map(function (s) {
          return Object.assign({}, s, { state: s.found ? "found" : s.disabled ? "disabled" : "missing" });
        }),
        entries: entries.map(function (e) {
          return Object.assign({}, e, { content: undefined });
        }),
        response: this.formatter.prettyJson(JSON.stringify(Object.assign({}, r, {
          content: r.content ? String(r.content).substring(0, 48) + "…" : "",
          password: r.password ? "••••••••" : null,
          entries: entries.map(function (e) {
            return Object.assign({}, e, { content: e.content ? String(e.content).substring(0, 32) + "…" : "" });
          }),
          resolution: parse(r.resolution, []),
          trace: undefined
        })))
      };
    },

    /** Download the file of a keystore (Lookup) through the REST API with the session's token. */
    downloadKeystore: function (id, name) {
      var headers = {};
      if (this.token()) {
        headers.Authorization = "Bearer " + this.token();
      }
      headers["Accept-Language"] = this.getModel("session").getProperty("/language") || "en";
      this.setBusy(true);
      return fetch(this.apiRoot() + "/keystores/" + encodeURIComponent(id) + "/file", { headers: headers })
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
          link.download = name || id;
          document.body.appendChild(link);
          link.click();
          document.body.removeChild(link);
          window.setTimeout(function () { URL.revokeObjectURL(link.href); }, 1000);
          this.toast("downloaded", [name || id]);
          this.refreshAll();
        }.bind(this), this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
    },

    /** Download of the selected keystore (customData: table). */
    onDownloadSelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.downloadKeystore(row.id, row.name);
      }
    },

    /** Reveal a stored password (Lookup) by id: shown once in a dialog, counted and audited. */
    revealPassword: function (id) {
      return this.invokeAction("RevealPassword", { id: id }).then(this.showRevealed.bind(this), this.showError.bind(this));
    },

    onRevealSelected: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.revealPassword(row.id);
      }
    },

    /** A read password: into the read dialog if it is open, else a message box with a copy button. */
    showRevealed: function (r) {
      var view = this.getModel("view");
      view.setProperty("/revealed", r);
      if (this._current === "readPassword" && this._openDialogControl && this._openDialogControl.isOpen()) {
        return;
      }
      MessageBox.information(this.text("passwordRevealed", [r.alias, r.applicationId ? r.accountId + "/" +
        r.applicationId : r.accountId]) + "\n\n" + r.password, {
        title: this.text("readPassword"),
        actions: [this.text("copy"), MessageBox.Action.CLOSE],
        emphasizedAction: MessageBox.Action.CLOSE,
        onClose: function (action) {
          if (action === this.text("copy")) {
            this.copyText(r.password);
          }
          view.setProperty("/revealed", null);
        }.bind(this)
      });
      this.refreshAll();
    },

    onCopyRevealed: function () {
      var r = this.getModel("view").getProperty("/revealed");
      if (r) {
        this.copyText(r.password);
      }
    },

    copyText: function (text) {
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(function () { this.toast("copied"); }.bind(this),
          function () { /* not allowed */ });
      }
    },

    /**
     * A file of an upload control (customData target = form path such as
     * "/form/keystore"): PEM text as it is, every binary file base64
     * encoded. Sets content, fileName, the format (from the extension) and
     * the name if it is still empty.
     */
    onFileChosen: function (event) {
      var source = event.getSource();
      var file = event.getParameter("files") && event.getParameter("files")[0];
      if (!file) {
        return;
      }
      var target = source.data("target");
      var view = this.getModel("view");
      var reader = new FileReader();
      reader.onload = function () {
        var bytes = new Uint8Array(reader.result);
        var text = "";
        for (var i = 0; i < bytes.length; i++) {
          text += String.fromCharCode(bytes[i]);
        }
        var isPem = text.indexOf("-----BEGIN") >= 0;
        var format = models.formatOf(file.name);
        view.setProperty(target + "/content", isPem ? text : window.btoa(text));
        view.setProperty(target + "/fileName", file.name);
        if (target === "/form/keystore") {
          view.setProperty(target + "/format", isPem ? "pem" : format && format !== "pem" ? format : "p12");
          if (!view.getProperty(target + "/name")) {
            view.setProperty(target + "/name", file.name);
          }
        } else if (target === "/form/entry") {
          view.setProperty(target + "/format", isPem ? "pem" : "der");
          if (!view.getProperty(target + "/alias")) {
            view.setProperty(target + "/alias", file.name.replace(/\.[^.]*$/, "").replace(/[^A-Za-z0-9._-]/g, "-"));
          }
        }
      };
      reader.readAsArrayBuffer(file);
    },

    onFileTooLarge: function () {
      this.toast("fileTooLarge");
    },

    /** Status switch of the keystore dialog. */
    onKeystoreStatus: function (event) {
      this.getModel("view").setProperty("/form/keystore/status", event.getParameter("state") ? "active" : "disabled");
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
          name: "uim.keystore.fragment." + def.fragment,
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

    /** Load an entity ("/Keystores('erp')") and open its dialog. */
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
      ["password", "content", "value", "adminPassword"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = "";
        }
      });
      ["maxKeystores", "maxEntries", "maxPasswords"].forEach(function (name) {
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

    /** MultiComboBox of the role dialog → form text "Read, Lookup". */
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
      return (form && form.number) || row.name || row.alias || row.displayName || row.id || "";
    }
  });
});
