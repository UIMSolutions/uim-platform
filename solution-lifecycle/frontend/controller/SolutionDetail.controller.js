sap.ui.define([
  "uim/solutionlifecycle/controller/BaseController",
  "uim/solutionlifecycle/model/models"
], function (BaseController, models) {
  "use strict";

  /**
   * One solution: its details, the state of its modules and its operations.
   * Update (Deploy) and undeploy (Manage) wait until a running operation
   * has ended.
   */
  return BaseController.extend("uim.solutionlifecycle.controller.SolutionDetail", {
    onInit: function () {
      this.attachPage("solution", "solutionTitle", "info", function (tab, args) {
        this._id = args.id;
        this.getModel("view").setProperty("/solution", { id: args.id, modules: [] });
        this.getView().bindElement({
          path: models.entityPath("Mtas", args.id),
          parameters: { $select: "modules,extensionDescriptor,updateArchiveId,updateVersion,namespace,busy,archiveId" },
          events: { dataReceived: this.onSolutionReceived.bind(this) }
        });
        this.loadModules();
        this.applyFilters("solutionOperations", this.eqFilters({ solutionId: args.id }));
      }, "solutions");
      this.followOperations("solution");
    },

    /** Gone (undeployed, or a stale link): back to the list. */
    onSolutionReceived: function (event) {
      if (event.getParameter("error")) {
        this.getRouter().navTo("solutions", {}, true);
        return;
      }
      this.loadModules();
    },

    /** The modules are a JSON text in the entity; the table needs rows. */
    loadModules: function () {
      var context = this.getView().getBindingContext();
      var id = this._id;
      if (!context) {
        return;
      }
      context.requestProperty("modules").then(function (text) {
        if (id === this._id) {
          this.getModel("view").setProperty("/solution/modules", models.modules(text));
        }
      }.bind(this), function () { /* reported by dataReceived */ });
    },

    /** The solution of the page as plain object (null before it is loaded). */
    solution: function () {
      var context = this.getView().getBindingContext();
      return context ? context.getObject() : null;
    },

    onUpdateSolution: function () {
      var s = this.solution();
      if (s) {
        this.openUpdate(s);
      }
    },

    onUndeploySolution: function () {
      var s = this.solution();
      if (s) {
        this.undeploy(s);
      }
    },

    /** "shop-api, shop-ui" */
    listText: function (values) {
      return this.formatter.join(values);
    }
  });
});
