sap.ui.define([
  "uim/buildapps/controller/BaseController",
  "uim/buildapps/model/models",
  "uim/buildapps/model/session"
], function (BaseController, models, session) {
  "use strict";

  /**
   * One build: its findings (in the UI language), the log and the figures
   * of the run. Deploy or withdraw it, download its bundle, build again,
   * open the application, delete it.
   */
  return BaseController.extend("uim.buildapps.controller.BuildDetail", {
    onInit: function () {
      this.attachPage("build", "buildTitle", "findings", function (tab, args) {
        if (this._id !== args.id) {
          this.getModel("view").setProperty("/build", null);
          this.getModel("view").setProperty("/app", { id: "", canEdit: false, canBuild: false, canManage: false });
        }
        this._id = args.id;
        this.loadBuild();
      }, "builds");
    },

    /** The build through the REST API (findings in the UI language) and the rights in its application. */
    loadBuild: function () {
      var view = this.getModel("view");
      this.setBusy(true);
      return session.get(this.apiRoot() + "/app-builds/" + encodeURIComponent(this._id), this.token()).then(function (build) {
        build.findings = models.jsonList(build.findings);
        view.setProperty("/build", build);
        view.setProperty("/pageTitle", build.name);
        return session.get(this.serviceUrl().replace(/\/$/, "") + models.entityPath("Applications", build.applicationId),
          this.token()).then(function (a) {
          view.setProperty("/app", a);
        });
      }.bind(this)).catch(this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    current: function () {
      return this.getModel("view").getProperty("/build");
    },

    afterBuildChange: function () {
      this.loadBuild();
    },

    onDetailTab: function (event) {
      this.getRouter().navTo("build", { id: this._id, tab: event.getParameter("key") }, true);
    },

    onRefreshBuild: function () {
      this.loadBuild();
    },

    onOpenApplication: function () {
      this.getRouter().navTo("application", { id: this.current().applicationId });
    },

    onFindingPress: function (event) {
      var f = event.getParameter("listItem").getBindingContext("view").getObject();
      this.openTarget(f.objectType, f.objectId, this.current().applicationId);
    },

    onDeploy: function () {
      var b = this.current();
      this.openDialog("deploy", { id: b.id, name: b.name, deployUrl: b.deployUrl || "" });
    },

    onWithdraw: function () {
      this.withdraw(this.current());
    },

    onDownload: function () {
      this.downloadBundle(this.current());
    },

    /** Build the current state of the application again. */
    onRebuild: function () {
      this.openBuildDialog(this.getModel("view").getProperty("/app"));
    },

    onDeleteBuild: function () {
      this.confirm("confirmDelete", [this.current().name]).then(function () {
        return session.remove(this.serviceUrl(), models.entityPath("Builds", this._id), this.token()).then(function () {
          this.toast("deleted");
          this.refreshAll();
          this.getRouter().navTo("builds", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
