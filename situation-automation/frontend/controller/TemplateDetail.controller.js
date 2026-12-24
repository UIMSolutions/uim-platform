sap.ui.define([
  "uim/situationautomation/controller/BaseController",
  "uim/situationautomation/model/models"
], function (BaseController, models) {
  "use strict";

  /**
   * One situation template: its details, its situations (processing) and
   * its automation rules (in the order they are evaluated). A situation runs
   * the first active rule whose condition matches; activating the template
   * allows new situations.
   */
  return BaseController.extend("uim.situationautomation.controller.TemplateDetail", {
    onInit: function () {
      this.attachPage("template", "templateTitle", "info", function (tab, args) {
        this._id = args.id;
        this.getView().bindElement({ path: models.entityPath("SituationTemplates", args.id), events: {
          dataReceived: function (event) {
            if (event.getParameter("error")) {
              this.getRouter().navTo("templates", {}, true);
            }
          }.bind(this)
        } });
        this.getModel("view").setProperty("/template/id", args.id);
        var filters = this.eqFilters({ situationTemplateId: args.id });
        this.applyFilters("templateSituations", filters);
        this.applyFilters("templateRules", filters);
      }, "templates");
    },

    /** The template of the page as plain object (null before it is loaded). */
    template: function () {
      var context = this.getView().getBindingContext();
      return context ? context.getObject() : null;
    },

    /** Re-read the template too (its figures change with every situation). */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      var context = this.getView().getBindingContext();
      if (context) {
        context.refresh();
      }
    },

    onEditTemplate: function () {
      this.editEntity("template", models.entityPath("SituationTemplates", this._id));
    },

    onActivate: function () {
      var t = this.template();
      if (t) {
        this.activateTemplate(t);
      }
    },

    onDeactivate: function () {
      var t = this.template();
      if (t) {
        this.deactivateTemplate(t);
      }
    },

    onDeleteTemplate: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      this.confirm("confirmDeleteTemplate", [context.getProperty("name")]).then(function () {
        return context.delete().then(function () {
          this.toast("deleted");
          this.getRouter().navTo("templates", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onNewTemplateSituation: function () {
      var t = this.template();
      if (t) {
        this.openSituationDialog(t);
      }
    },

    onNewTemplateRule: function () {
      var t = this.template();
      if (t) {
        this.openRuleDialog(t);
      }
    }
  });
});
