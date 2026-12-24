sap.ui.define([
  "uim/htmlrepository/controller/BaseController",
  "uim/htmlrepository/model/session"
], function (BaseController, session) {
  "use strict";

  /**
   * The routes of the tenant (path prefix → application): create, edit and
   * delete (Manage), the route tester (which application, version and
   * file answer a path) and the content cache (statistics, purge).
   */
  return BaseController.extend("uim.htmlrepository.controller.Routes", {
    onInit: function () {
      this.attachPage("routes", "navRoutes", "", function () {
        this.loadAppChoices();
        this.loadCache();
        this.onFilter();
      });
    },

    onFilter: function () {
      this.applyFilters("routesTable", this.eqFilters({ appId: this.getModel("view").getProperty("/routeApp") }));
    },

    onClearFilter: function () {
      this.resetFilters({ routeApp: "" }, this.onFilter);
    },

    onEditRoute: function () {
      var context = this.selected("routesTable");
      if (context) {
        this.loadAppChoices().then(function () {
          this.editEntity("route", context.getPath());
        }.bind(this));
      }
    },

    onRouteApp: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("app", { id: row.appId, tab: "routes" });
    },

    /** Resolve a path like the content delivery does (longest source, then priority; SPA fallback). */
    onResolve: function () {
      var view = this.getModel("view");
      var path = String(view.getProperty("/resolve/path") || "").trim() || "/";
      this.setBusy(true);
      session.get(this.apiRoot() + "/routes/resolve?path=" + encodeURIComponent(path), this.token()).then(function (r) {
        r.reasonText = r.reason ? this.text("reason_" + r.reason.replace(/\./g, "_")) : "";
        view.setProperty("/resolve/result", r);
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    onResolvedApp: function () {
      var r = this.getModel("view").getProperty("/resolve/result");
      if (r && r.appId) {
        this.getRouter().navTo("app", { id: r.appId });
      }
    },

    loadCache: function () {
      var view = this.getModel("view");
      return session.get(this.apiRoot() + "/cache", this.token()).then(function (c) {
        c.bytesText = this.formatter.bytes(c.bytes);
        view.setProperty("/cache", c);
      }.bind(this), function () {
        view.setProperty("/cache", {});
      });
    },

    onPurgeCache: function () {
      this.invokeAction("PurgeContentCache", {}).then(function (r) {
        this.toast("cachePurged", [r.entries]);
        this.loadCache();
      }.bind(this), this.showError.bind(this));
    },

    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.loadCache();
    }
  });
});
