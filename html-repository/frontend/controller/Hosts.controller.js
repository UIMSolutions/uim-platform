sap.ui.define([
  "uim/htmlrepository/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The app hosts of the tenant: filters (state, plan), full-text search,
   * create, edit, suspend, resume and delete (Manage). The usage bar shows
   * the stored bytes against the size limit of the host; a row lists the
   * applications of the host.
   */
  return BaseController.extend("uim.htmlrepository.controller.Hosts", {
    onInit: function () {
      this.attachPage("hosts", "navHosts", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("hostsTable", this.eqFilters({
        status: view.getProperty("/hostStatus"),
        plan: view.getProperty("/hostPlan")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ hostStatus: "", hostPlan: "" }, this.onFilter);
    },

    /** "12.5 MB / 100 MB" */
    usageText: function (usedBytes, sizeLimitMb) {
      return this.formatter.bytes(usedBytes) + " / " + this.formatter.count(sizeLimitMb) + " MB";
    },

    /** 80 % warns, 95 % is an error. */
    usageState: function (percent) {
      var p = this.formatter.num(percent) || 0;
      return p >= 95 ? "Error" : p >= 80 ? "Warning" : "Success";
    },

    /** A row: the applications of the host. */
    onOpenHost: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.showApps({ appHost: row.id });
    }
  });
});
