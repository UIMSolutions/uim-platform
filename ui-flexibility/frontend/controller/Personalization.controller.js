sap.ui.define([
  "uim/uiflexibility/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** The caller's own personalization across all applications (settings, USER layer variants and changes). */
  return BaseController.extend("uim.uiflexibility.controller.Personalization", {
    onInit: function () {
      this.attachPage("personalization", "navPersonalization", "settings", function () {
        var user = this.getModel("session").getProperty("/user");
        this.applyFilters("mySettingsTable", this.eqFilters({ userId: user }));
        this.applyFilters("myVariantsTable", this.eqFilters({ layer: "USER", userId: user }));
        this.applyFilters("myChangesTable", this.eqFilters({ layer: "USER", userId: user }));
      });
    },

    onReset: function () {
      var app = this.byId("resetApplication").getSelectedKey();
      if (!app) {
        this.toast("selectApplication");
        return;
      }
      this.confirm("confirmReset").then(function () {
        this.invokeAction("ResetPersonalization", { applicationId: app }).then(function (r) {
          this.toast("resetDone", [r.personalizations, r.changes, r.variants]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
