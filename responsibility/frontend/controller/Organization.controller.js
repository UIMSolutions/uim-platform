sap.ui.define([
  "uim/responsibility/controller/BaseController"
], function (BaseController) {
  "use strict";

  var TABLES = ["teamsTable", "membersTable", "functionsTable", "categoriesTable", "teamTypesTable"];

  /**
   * The organization (maintain: Maintain): the team hierarchy with its
   * status, team members with RACI roles, functions and validity, member
   * functions, team categories and team types. The members can be filtered
   * by team and role.
   */
  return BaseController.extend("uim.responsibility.controller.Organization", {
    onInit: function () {
      this.attachPage("organization", "navOrganization", "teams", function () {
        TABLES.forEach(function (id) {
          if (id === "membersTable") {
            this.onMemberFilter();
            return;
          }
          var binding = this.byId(id).getBinding("items");
          if (binding.isSuspended()) {
            binding.resume();
          }
        }.bind(this));
      });
    },

    onMemberFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("membersTable", this.eqFilters({
        teamId: view.getProperty("/memberTeam"),
        role: view.getProperty("/memberRole")
      }));
    },

    onClearMemberFilters: function () {
      var view = this.getModel("view");
      view.setProperty("/memberTeam", "");
      view.setProperty("/memberRole", "");
      this.onMemberFilter();
    },

    /** Row press or button: the members of the team. */
    onShowMembers: function (event) {
      var item = event.getParameter("listItem");
      var row = item ? item.getBindingContext().getObject() : this.selectedObject("teamsTable");
      if (row) {
        var view = this.getModel("view");
        view.setProperty("/memberTeam", row.id);
        view.setProperty("/memberRole", "");
        this.getRouter().navTo("organization", { tab: "members" });
      }
    },

    /** New members join the team of the member filter. */
    dialogPrefill: function (key) {
      var team = this.getModel("view").getProperty("/memberTeam");
      return key === "member" && team ? { teamId: team } : {};
    }
  });
});
