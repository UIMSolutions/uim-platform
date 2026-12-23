sap.ui.define([
  "uim/buildapps/controller/BaseController",
  "uim/buildapps/model/models",
  "uim/buildapps/model/session",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator"
], function (BaseController, models, session, Filter, FilterOperator) {
  "use strict";

  /** Tables of the tabs; each shows the content of the application. */
  var TABLES = { pages: "pagesTable", entities: "entitiesTable", connections: "connectionsTable", flows: "flowsTable",
    builds: "appBuildsTable", members: "membersTable" };

  /**
   * One application: its pages (with a preview of the component tree), data
   * entities, connections, logic flows, builds and project members, the
   * check with its findings, and its attributes. What the user may do comes
   * with the application (canEdit, canBuild, canManage: the permissions
   * and the role in the project).
   */
  return BaseController.extend("uim.buildapps.controller.ApplicationDetail", {
    onInit: function () {
      this.attachPage("application", "applicationTitle", "pages", function (tab, args) {
        var path = models.entityPath("Applications", args.id);
        var view = this.getModel("view");
        if (this._id !== args.id) {
          view.setProperty("/app", { id: args.id, canEdit: false, canBuild: false, canManage: false });
          this.resetCheck();
          view.setProperty("/preview", { name: "", nodes: [] });
          this._filtered = {};
        }
        this._id = args.id;
        this._path = path;
        this.getView().bindElement({
          path: path,
          parameters: { $select: "owner,errors,warnings,lastBuildId,iconUrl,themeConfig,globalVariables," +
            "defaultLanguage,createdAt,createdBy,updatedAt,updatedBy,canEdit,canBuild,canManage,status" },
          events: {
            dataReceived: function (event) {
              if (event.getParameter("error")) {
                this.showError(event.getParameter("error"));
              }
              this.takeOver();
            }.bind(this)
          }
        });
        this.takeOver();
        this.showTab(tab);
      }, "applications");
    },

    /** The loaded application: shell title and the rights of the user. */
    takeOver: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      context.requestObject().then(function (a) {
        if (a) {
          this.getModel("view").setProperty("/pageTitle", a.name);
          this.getModel("view").setProperty("/app", { id: a.id, name: a.name, appType: a.appType, version: a.version,
            status: a.status, canEdit: !!a.canEdit, canBuild: !!a.canBuild, canManage: !!a.canManage });
        }
      }.bind(this)).catch(function () { /* shown by dataReceived */ });
    },

    /** Load the content of a tab on its first visit. */
    showTab: function (tab) {
      var table = TABLES[tab];
      if (table && !this._filtered[tab]) {
        this._filtered[tab] = true;
        this.applyFilters(table, [new Filter("applicationId", FilterOperator.EQ, this._id)]);
      }
      if (tab === "check" && !this.getModel("view").getProperty("/check/done")) {
        this.onCheck();
      }
    },

    onDetailTab: function (event) {
      this.getRouter().navTo("application", { id: this._id, tab: event.getParameter("key") }, true);
    },

    /** Changed content: the findings are out of date. */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.resetCheck();
      this.getModel("view").setProperty("/preview", { name: "", nodes: [] });
      var view = this.getModel("view");
      if (view.getProperty("/page") === "application" && view.getProperty("/tab") === "check") {
        this.onCheck();
      }
    },

    current: function () {
      return this.getModel("view").getProperty("/app");
    },

    // ── check ─────────────────────────────────────────────────────────────
    resetCheck: function () {
      this.getModel("view").setProperty("/check", { done: false, valid: false, errors: 0, warnings: 0, findings: [] });
    },

    /** The findings of the application (in the UI language). */
    onCheck: function () {
      var id = this._id;
      session.get(this.apiRoot() + "/applications/" + encodeURIComponent(id) + "/check", this.token()).then(function (r) {
        if (id === this._id) {
          this.getModel("view").setProperty("/check", { done: true, valid: !!r.valid, errors: r.errors, warnings: r.warnings,
            findings: models.jsonList(r.findings) });
        }
      }.bind(this), this.showError.bind(this));
    },

    onFindingPress: function (event) {
      var f = event.getParameter("listItem").getBindingContext("view").getObject();
      if (f.objectType === "application") {
        this.onEditApplication();
      } else {
        this.openTarget(f.objectType, f.objectId, this._id);
      }
    },

    // ── content ───────────────────────────────────────────────────────────
    /** New content belongs to this application. */
    dialogPrefill: function (key) {
      if (key === "flow") {
        this.loadPageChoices();
      }
      return { applicationId: this._id };
    },

    editRow: function (dialog) {
      if (dialog === "flow") {
        this.loadPageChoices();
      }
      BaseController.prototype.editRow.apply(this, arguments);
    },

    /** The pages of the application for the flow dialog. */
    loadPageChoices: function () {
      var view = this.getModel("view");
      session.get(this.apiRoot() + "/applications/" + encodeURIComponent(this._id) + "/pages?$top=500", this.token())
        .then(function (r) {
          view.setProperty("/pageChoices", [{ id: "", name: this.text("noPage") }].concat(r.resources || []));
        }.bind(this), function () {
          view.setProperty("/pageChoices", []);
        });
    },

    /** The selected page: its component tree as a preview. */
    onPageSelect: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getModel("view").setProperty("/preview", { name: row.name, nodes: models.treeNodes(row.componentTree) });
      this.byId("pageTree").expandToLevel(5);
    },

    /** "text – My orders" (a node of the component tree) */
    treeText: function (component, info) {
      return info ? component + " – " + info : component || "";
    },

    // ── application ───────────────────────────────────────────────────────
    onEditApplication: function () {
      this.editEntity("application", this._path);
    },

    onBuild: function () {
      this.openBuildDialog(this.current());
    },

    onOpenBuildPage: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("build", { id: row.id });
    },

    /** Archive (read only) or bring back as a draft. */
    onArchive: function (event) {
      var status = event.getSource().data("status");
      var app = this.current();
      var run = function () {
        this.setBusy(true);
        this.patchEntity("Applications", app.id, { status: status }).then(function () {
          this.toast("statusChanged", [app.name, this.enumText(status)]);
          this.refreshAll();
        }.bind(this), this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
      }.bind(this);
      if (status === "archived") {
        this.confirm("confirmArchive", [app.name]).then(run);
      } else {
        run();
      }
    },

    onDeleteApplication: function () {
      var app = this.current();
      this.confirm("confirmDeleteApplication", [app.name]).then(function () {
        return session.remove(this.serviceUrl(), this._path, this.token()).then(function () {
          this.toast("deleted");
          this._id = "";
          this.getView().unbindElement();
          BaseController.prototype.refreshAll.call(this);
          this.getRouter().navTo("applications", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
