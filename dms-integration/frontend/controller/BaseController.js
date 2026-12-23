sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/UIComponent",
  "sap/ui/core/routing/History",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/ui/core/Fragment",
  "uim/dms/model/formatter",
  "uim/dms/model/models",
  "uim/dms/model/session",
  "uim/dms/model/dialogs",
  "sap/base/strings/formatMessage"
], function (Controller, UIComponent, History, Filter, FilterOperator, MessageBox, MessageToast, Fragment, formatter, models,
  session, DIALOGS, formatMessage) {
  "use strict";

  /**
   * Shared behaviour of all pages: navigation (also to the targets of
   * search hits and notifications), generic dialogs for create / edit,
   * delete, unbound OData actions, repository checks, check-out / check-in,
   * content up- and downloads and the lifecycle of documents, the details
   * of an object (with versions and permissions) and table filters. The
   * header (search, notifications, help, user menu) is in the App controller.
   */
  return Controller.extend("uim.dms.controller.BaseController", {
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

    /** Binding formatter: an i18n pattern with the other parts as {0}, {1} … ("{0} documents"). */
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

    /** Root of the REST API (search, notifications): "/api/v1/dms-integration". */
    apiRoot: function () {
      return "/api/v1/dms-integration";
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
     * An object of a search hit or a notification: repositories, folders,
     * documents and permissions (their list with the details), tenant, user, role and the audit log
     * (admin tabs).
     */
    openTarget: function (type, id) {
      var router = this.getRouter();
      var view = this.getModel("view");
      var entity = models.entityOf(type);
      if (entity) {
        router.navTo(entity.route, id ? { id: id } : {});
        return;
      }
      switch (type) {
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

    /** Open a list page with filters ({status: "active"}); the others are cleared. */
    showList: function (route, filters) {
      this.getModel("view").setProperty("/filters/" + route, Object.assign(models.emptyFilters()[route], filters || {}));
      this.getRouter().navTo(route);
    },

    // ── repositories and documents ────────────────────────────────────────
    /** Check a repository (CheckRepository): a toast if it is usable, else the reason. */
    checkRepository: function (id) {
      return this.invokeAction("CheckRepository", { id: id }).then(function (result) {
        this.refreshAll();
        if (result.ok) {
          this.toast("repositoryOk");
        } else {
          MessageBox.warning(this.text("repositoryFailed", [result.message || ""]));
        }
        return result;
      }.bind(this), this.showError.bind(this));
    },

    /**
     * A step of a document: checkout, cancel (the check-out), checkin (a
     * dialog with the version), upload (a dialog with the file), download,
     * activate, obsolete, archive or restore.
     */
    documentAction: function (action, id, name) {
      switch (action) {
      case "checkin":
        return this.openDialog("checkin", { id: id, name: name || id });
      case "upload":
        return this.openDialog("upload", { id: id, name: name || id }).then(function (dialog) {
          var uploader = this.byId("upload-file");
          if (uploader) {
            uploader.clear();
          }
          return dialog;
        }.bind(this));
      case "download":
        return this.download(this.apiRoot() + "/documents/" + encodeURIComponent(id) + "/content", name);
      default:
        break;
      }
      var actions = { checkout: "CheckOutDocument", cancel: "CancelCheckOut", activate: "ActivateDocument",
        obsolete: "ObsoleteDocument", archive: "ArchiveDocument", restore: "RestoreDocument" };
      return this.invokeAction(actions[action], { id: id }).then(function (doc) {
        this.refreshAll();
        this.toast("document_" + action, [doc.name, this.formatter.enumText.call(this, doc.status)]);
        return doc;
      }.bind(this), this.showError.bind(this));
    },

    showCheckedIn: function (doc) {
      this.refreshAll();
      this.toast("document_checkin", [doc.name, doc.versionLabel]);
    },

    /** The file of the upload dialog (FileUploader change). */
    onFileChange: function (event) {
      var file = event.getParameter("files") && event.getParameter("files")[0];
      var view = this.getModel("view");
      view.setProperty("/form/upload/file", file || null);
      view.setProperty("/form/upload/fileName", file ? file.name : "");
    },

    /** PUT /documents/{id}/content with the chosen file: a new version, or the working copy if checked out. */
    uploadContent: function (form) {
      if (!form.file) {
        this.toast("requiredMissing");
        return;
      }
      var headers = { "Accept": "application/json", "Content-Type": form.file.type || "application/octet-stream" };
      if (this.token()) {
        headers.Authorization = "Bearer " + this.token();
      }
      this.setBusy(true);
      fetch(this.apiRoot() + "/documents/" + encodeURIComponent(form.id) + "/content?fileName=" +
        encodeURIComponent(form.fileName), { method: "PUT", headers: headers, body: form.file, credentials: "same-origin" })
        .then(function (response) {
          return response.json().catch(function () { return {}; }).then(function (json) {
            if (!response.ok) {
              var error = new Error((json.error && json.error.message) || response.statusText);
              error.status = response.status;
              throw error;
            }
            return json;
          });
        }).then(function (doc) {
          this.onCloseDialog();
          this.refreshAll();
          this.toast("contentUploaded", [doc.name || form.name, doc.versionLabel || ""]);
        }.bind(this), this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
    },

    /** Download a content (REST, with the token of the session) as a file. */
    download: function (url, fallbackName) {
      var headers = {};
      if (this.token()) {
        headers.Authorization = "Bearer " + this.token();
      }
      this.setBusy(true);
      return fetch(url, { headers: headers, credentials: "same-origin" }).then(function (response) {
        if (!response.ok) {
          return response.json().catch(function () { return {}; }).then(function (json) {
            var error = new Error((json.error && json.error.message) || response.statusText);
            error.status = response.status;
            throw error;
          });
        }
        var disposition = response.headers.get("Content-Disposition") || "";
        var match = /filename\*?=(?:UTF-8'')?"?([^";]+)"?/i.exec(disposition);
        var name = match ? decodeURIComponent(match[1]) : (fallbackName || "download");
        return response.blob().then(function (blob) {
          var link = document.createElement("a");
          link.href = URL.createObjectURL(blob);
          link.download = name;
          document.body.appendChild(link);
          link.click();
          window.setTimeout(function () {
            URL.revokeObjectURL(link.href);
            link.remove();
          }, 1000);
        });
      }).catch(this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    // ── details of an object ──────────────────────────────────────────────
    /** Read an object and show all its attributes. */
    openDetails: function (set, id) {
      this.setBusy(true);
      return session.get(this.serviceUrl().replace(/\/$/, "") + models.entityPath(set, id), this.token()).then(function (row) {
        return this.showDetails(set, row);
      }.bind(this), function (error) {
        this.showError(error);
        this.onDetailsClosed();
      }.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    showDetails: function (set, row) {
      var entity = models.ENTITIES[set];
      var view = this.getModel("view");
      view.setProperty("/details", {
        set: set, id: row.id, dialog: entity.dialog || "", status: row.status || "",
        title: this.text(entity.title) + ": " + (row.name || row.targetName || row.id),
        rows: this.detailRows(row),
        content: row.lastError || "",
        contentLabel: row.lastError ? this.text("attr_lastError") : "",
        name: row.name || row.id,
        checkedOut: !!row.checkedOut, checkedOutBy: row.checkedOutBy || "", hasContent: !!row.hasContent,
        versions: [], permissions: []
      });
      if (set === "Documents") {
        this.loadDocumentHistory(row.id);
      }
      this._details = this._details || Fragment.load({
        id: this.getView().getId(), name: "uim.dms.fragment.DetailsDialog", controller: this
      }).then(function (dialog) {
        this.getView().addDependent(dialog);
        return dialog;
      }.bind(this));
      return this._details.then(function (dialog) { dialog.open(); });
    },

    /** The attributes of a row as [{label, value}]: names instead of ids, translated values, no empty ones. */
    detailRows: function (row) {
      return models.detailMembers(row).map(function (name) {
        var value = row[name];
        var text;
        if (typeof value === "boolean") {
          text = this.text(value ? "yes" : "no");
        } else if (Array.isArray(value)) {
          text = value.join(", ");
        } else if (/Bytes$/.test(name)) {
          text = Number(value) > 0 || name !== "capacityLimitBytes" ? this.formatter.bytes(value) : this.text("unlimited");
        } else if (/At$/.test(name)) {
          text = this.formatter.dateTime(value);
        } else if (typeof value === "number") {
          text = this.formatter.count(value);
        } else {
          text = models.ENUM_ATTRIBUTES.indexOf(name) >= 0 ? this.formatter.enumText.call(this, value) : String(value);
        }
        return { label: this.text("attr_" + name), value: text };
      }.bind(this));
    },

    /** The versions and the permissions of a document for its details. */
    loadDocumentHistory: function (id) {
      var view = this.getModel("view");
      var root = this.serviceUrl().replace(/\/$/, "");
      var key = "'" + String(id).replace(/'/g, "''") + "'";
      session.get(root + "/DocumentVersions?$filter=" + encodeURIComponent("documentId eq " + key) +
        "&$orderby=" + encodeURIComponent("createdAt desc"), this.token()).then(function (r) {
        if (view.getProperty("/details/id") === id) {
          var rank = function (v) {
            var p = String(v.versionLabel || "0.0").split(".");
            return Number(p[0]) * 100000 + Number(p[1] || 0);
          };
          view.setProperty("/details/versions", (r.value || []).sort(function (a, b) { return rank(b) - rank(a); }));
        }
      }, function () { /* no versions shown */ });
      session.get(root + "/Permissions?$filter=" + encodeURIComponent("documentId eq " + key), this.token())
        .then(function (r) {
          if (view.getProperty("/details/id") === id) {
            view.setProperty("/details/permissions", r.value || []);
          }
        }, function () { /* Read may not list them */ });
    },

    /** Download a version from the details. */
    onDownloadVersion: function (event) {
      var version = event.getSource().getBindingContext("view").getObject();
      this.download(this.apiRoot() + "/versions/" + encodeURIComponent(version.id) + "/content", version.fileName);
    },

    closeDetails: function () {
      return this._details.then(function (dialog) { dialog.close(); });
    },

    onCloseDetails: function () {
      this.closeDetails();
    },

    /** After the details closed (override: back to the list's address). */
    onDetailsClosed: function () {},

    onEditDetails: function () {
      var details = this.getModel("view").getProperty("/details");
      this.closeDetails();
      this.editEntity(details.dialog, models.entityPath(details.set, details.id));
    },

    onCheckDetails: function () {
      this.checkRepository(this.getModel("view").getProperty("/details/id")).then(this.closeDetails.bind(this));
    },

    /** Buttons of the details of a document (customData action: checkout, checkin, upload, download, activate …). */
    onDocumentDetails: function (event) {
      var details = this.getModel("view").getProperty("/details");
      var action = event.getSource().data("action");
      if (action !== "download") {
        this.closeDetails();
      }
      this.documentAction(action, details.id, details.name);
    },

    copyText: function (text) {
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(function () { this.toast("copied"); }.bind(this),
          function () { /* not allowed */ });
      }
    },

    onCopyContent: function () {
      this.copyText(this.getModel("view").getProperty("/details/content"));
    },

    // ── dialogs ─────────────────────────────────────────────────────────────
    /** Prefill of a dialog opened from a toolbar: the repository and folder the list is filtered by. */
    dialogPrefill: function () {
      var view = this.getModel("view");
      var filters = view.getProperty("/filters/" + view.getProperty("/page")) || {};
      var prefill = {};
      ["repositoryId", "folderId"].forEach(function (name) {
        if (filters[name]) {
          prefill[name] = filters[name];
        }
      });
      if (view.getProperty("/page") === "folders" && filters.repositoryId) {
        prefill.parentFolderId = "";
      }
      return prefill;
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
          name: "uim.dms.fragment." + def.fragment,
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

    /** Load an entity ("/Documents('msa')") and open its dialog. */
    editEntity: function (dialog, path) {
      this.setBusy(true);
      return session.get(this.serviceUrl().replace(/\/$/, "") + path, this.token()).then(function (row) {
        this.editRow(dialog, row);
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    /**
     * Lists become text "a, b" (OData rows carry them as "<name>Text");
     * only the members named like a dialog field are copied. Secrets come back masked: the fields stay empty (empty
     * keeps the stored value).
     */
    editRow: function (dialog, row) {
      var form = models.emptyForms()[dialog];
      Object.keys(form).forEach(function (name) {
        var value = row[name] !== undefined && row[name] !== null ? row[name] : row[name + "Text"];
        if (value !== undefined && value !== null) {
          form[name] = Array.isArray(value) ? value.join(", ") : value;
        }
      });
      ["password", "adminPassword"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = "";
        }
      });
      ["maxRepositories", "maxDocuments", "maxUsers"].forEach(function (name) {
        if (form[name] !== undefined) {
          form[name] = row[name] ? String(row[name]) : "";
        }
      });
      if (form.capacityMb !== undefined) {
        form.capacityMb = row.capacityLimitBytes ? String(Math.round(Number(row.capacityLimitBytes) / 1048576)) : "";
      }
      if (form.target !== undefined) {
        form.target = row.targetKind || "folder";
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

    /** MultiComboBox of the role dialog → form text "Read, Write". */
    onRoleScopes: function (event) {
      this.getModel("view").setProperty("/form/role/scopes", event.getSource().getSelectedKeys().join(", "));
    },

    /** The current form, or null (toast) if a required field is empty. */
    currentForm: function () {
      var key = this._current;
      var form = Object.assign({}, this.getModel("view").getProperty("/form/" + key));
      var required = DIALOGS[key].required || [];
      var missing = (typeof required === "function" ? required(form) : required).some(function (name) {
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
      if (def.custom) {
        this[def.custom](form);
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
      return (form && form.number) || row.name || row.displayName || row.id || "";
    }
  });
});
