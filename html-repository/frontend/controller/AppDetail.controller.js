sap.ui.define([
  "uim/htmlrepository/controller/BaseController",
  "uim/htmlrepository/model/models",
  "uim/htmlrepository/model/session"
], function (BaseController, models, session) {
  "use strict";

  /**
   * One application: its versions (draft → active → deprecated →
   * archived; upload into drafts, copy, archive, deploy and rollback), the
   * files of a version, the deployment history and the routes that serve
   * it. Released versions are immutable: changes go into a new draft.
   */
  return BaseController.extend("uim.htmlrepository.controller.AppDetail", {
    onInit: function () {
      this.attachPage("app", "appPageTitle", "versions", function (tab, args) {
        this._id = args.id;
        this.getView().bindElement({ path: models.entityPath("Apps", args.id), events: {
          dataReceived: function (event) {
            if (event.getParameter("error")) {
              this.getRouter().navTo("apps", {}, true);
            }
          }.bind(this)
        } });
        var filters = this.eqFilters({ appId: args.id });
        this.applyFilters("appVersions", filters);
        this.applyFilters("appDeployments", filters);
        this.applyFilters("appRoutes", filters);
        this.loadVersions();
      }, "apps");
    },

    /** The application of the page as plain object (null before it is loaded). */
    app: function () {
      var context = this.getView().getBindingContext();
      return context ? context.getObject() : null;
    },

    /**
     * The versions for the file browser (newest first); the files of the
     * active version are shown, else those of the newest one.
     */
    loadVersions: function (keep) {
      var view = this.getModel("view");
      var filter = encodeURIComponent("appId eq '" + String(this._id).replace(/'/g, "''") + "'");
      return session.get(this.serviceUrl() + "AppVersions?$filter=" + filter + "&$orderby=createdAt desc&$top=200",
        this.token()).then(function (r) {
        var versions = (r.value || []).map(function (v) {
          return { id: v.id, versionCode: v.versionCode, status: v.status,
            text: v.versionCode + " · " + this.enumText(v.status) };
        }.bind(this));
        view.setProperty("/app/versions", versions);
        var current = keep && versions.filter(function (v) { return v.id === view.getProperty("/app/versionId"); })[0];
        var chosen = current || versions.filter(function (v) { return v.status === "active"; })[0] || versions[0];
        this.showVersionFiles(chosen);
      }.bind(this), this.showError.bind(this));
    },

    showVersionFiles: function (version) {
      var view = this.getModel("view");
      view.setProperty("/app/versionId", version ? version.id : "");
      view.setProperty("/app/versionCode", version ? version.versionCode : "");
      this.applyFilters("appFiles", this.eqFilters({ versionId: version ? version.id : "-" }));
    },

    onFilesVersion: function (event) {
      var id = event.getParameter("selectedItem").getKey();
      var version = this.getModel("view").getProperty("/app/versions").filter(function (v) { return v.id === id; })[0];
      this.showVersionFiles(version);
    },

    /** A version row: its files. */
    onShowFiles: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.showVersionFiles(row);
      this.getRouter().navTo("app", { id: this._id, tab: "files" }, true);
    },

    onDownloadFile: function (event) {
      this.downloadFile(event.getParameter("listItem").getBindingContext().getObject());
    },

    /** The first 12 characters of a SHA-256 checksum. */
    shortHash: function (hash) {
      return hash ? String(hash).substring(0, 12) + "…" : "";
    },

    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      if (this._id) {
        this.loadVersions(true);
      }
    },

    // ── the application ──────────────────────────────────────────────────
    onOpenContent: function () {
      var a = this.app();
      if (a) {
        this.openContent(a);
      }
    },

    onDeploy: function () {
      var a = this.app();
      if (a) {
        this.openDeploy(a);
      }
    },

    onUndeploy: function () {
      var a = this.app();
      if (a) {
        this.openUndeploy(a);
      }
    },

    onEditApp: function () {
      this.loadHostChoices().then(function () {
        this.editEntity("app", models.entityPath("Apps", this._id));
      }.bind(this));
    },

    /** Delete: refused by the backend while the application is deployed; versions and files go with it. */
    onDeleteApp: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      this.confirm("confirmDeleteApp", [context.getProperty("name")]).then(function () {
        return context.delete().then(function () {
          this.toast("deleted");
          this.getRouter().navTo("apps", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    // ── versions ─────────────────────────────────────────────────────────
    onNewVersion: function () {
      var a = this.app();
      if (a) {
        this.openVersionDialog(a);
      }
    },

    onEditVersion: function () {
      var row = this.selectedObject("appVersions");
      if (!row) {
        return;
      }
      if (row.status !== "draft") {
        this.toast("versionReadOnly", [row.versionCode]);
        return;
      }
      this.editRow("version", Object.assign({}, row, { appName: (this.app() || {}).name }));
    },

    onUploadSelected: function () {
      var row = this.selectedObject("appVersions");
      if (row) {
        this.openUpload(row);
      }
    },

    onDeployVersion: function () {
      var row = this.selectedObject("appVersions");
      var a = this.app();
      if (row && a) {
        this.openDeploy(a, row);
      }
    },

    onCopySelected: function () {
      var row = this.selectedObject("appVersions");
      if (row) {
        this.openCopyVersion(row);
      }
    },

    onArchiveSelected: function () {
      var row = this.selectedObject("appVersions");
      if (row) {
        this.archiveVersion(row);
      }
    },

    // ── routes ───────────────────────────────────────────────────────────
    onNewAppRoute: function () {
      var a = this.app();
      if (a) {
        this.openRouteDialog(a);
      }
    },

    onEditRoute: function () {
      var context = this.selected("appRoutes");
      if (context) {
        this.loadAppChoices().then(function () {
          this.editEntity("route", context.getPath());
        }.bind(this));
      }
    }
  });
});
