sap.ui.define([
  "uim/applicationvulnerability/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox"
], function (BaseController, Filter, FilterOperator, MessageBox) {
  "use strict";

  /**
   * The vulnerability database of the tenant: advisories (CVE, GHSA) with
   * the affected version ranges of a package and the fixed version.
   * Maintained by Configure; the built-in catalog loads well-known ones.
   * A search hit or notification opens the page searched for its id.
   */
  return BaseController.extend("uim.applicationvulnerability.controller.Advisories", {
    onInit: function () {
      this.attachPage("advisories", "navAdvisories", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      var filters = this.eqFilters({
        severity: view.getProperty("/advisorySeverity"),
        ecosystem: view.getProperty("/advisoryEcosystem")
      });
      if (view.getProperty("/advisoryExploited")) {
        filters.push(new Filter("exploited", FilterOperator.EQ, true));
      }
      this.applyFilters("advisoriesTable", filters);
      var query = view.getProperty("/advisoryQuery");
      this.byId("advisoriesTable").getBinding("items").changeParameters({ $search: query ? query : undefined });
    },

    onSearch: function () {
      this.onFilter();
    },

    onClearFilter: function () {
      this.resetFilters({ advisorySeverity: "", advisoryEcosystem: "", advisoryExploited: false, advisoryQuery: "" },
        this.onFilter);
    },

    /** Description, CVSS vector and references of an advisory. */
    onAdvisoryDetails: function (event) {
      var a = event.getParameter("listItem").getBindingContext().getObject();
      var lines = [
        a.title,
        "",
        this.text("colSeverity") + ": " + this.enumText(a.severity) + (a.cvssScore ? " (CVSS " + this.formatter.cvss(a.cvssScore)
          + (a.cvssVector ? ", " + a.cvssVector : "") + ")" : ""),
        this.text("colPackage") + ": " + this.enumText(a.ecosystem) + " · " + a.packageName,
        this.text("colAffectedVersions") + ": " + a.affectedVersions,
        this.text("colFixedVersion") + ": " + (a.fixedVersion || "—"),
        this.text("colAffectedApps") + ": " + this.formatter.count(a.affectedApplications)
      ];
      if (a.exploited) {
        lines.push(this.text("knownExploitedHint"));
      }
      if (a.description) {
        lines.push("", a.description);
      }
      if (a.references && a.references.length) {
        lines.push("", this.text("colReferences") + ":", a.references.join("\n"));
      }
      MessageBox.show(lines.join("\n"), { title: a.id, icon: a.exploited ? MessageBox.Icon.WARNING
        : MessageBox.Icon.INFORMATION, contentWidth: "40rem" });
    },

    onLoadCatalog: function () {
      this.invokeAction("LoadAdvisoryCatalog", {}).then(function (r) {
        this.toast("catalogLoaded", [r.advisories]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
