sap.ui.define([
  "uim/datasphere/composer/controller/BaseController",
  "uim/datasphere/composer/model/models",
  "uim/datasphere/composer/model/session"
], function (BaseController, models, session) {
  "use strict";

  /**
   * A unified customer profile: the golden record (the survivors of the
   * merged source records by quality rank and recency) and the source
   * records it was composed from (each opens its data product).
   */
  return BaseController.extend("uim.datasphere.composer.controller.ProfileDetail", {
    onInit: function () {
      this.attachPage("profile", "pageProfile", "", function (tab, args) {
        this.getModel("view").setProperty("/navKey", "profiles");
        this._id = args.id;
        this.load();
      });
    },

    load: function () {
      var view = this.getModel("view");
      var base = this.serviceUrl();
      return session.get(base + models.entityPath("Profiles", this._id).substring(1), this.token()).then(function (p) {
        p.sources = [];
        view.setProperty("/profile", p);
        view.setProperty("/pageTitle", p.name);
        var ids = models.list(p.sourceRecordIdsText);
        if (!ids.length) {
          return null;
        }
        var filter = ids.map(function (id) { return "id eq '" + id.replace(/'/g, "''") + "'"; }).join(" or ");
        return session.get(base + "Records?$filter=" + encodeURIComponent(filter) + "&$top=200", this.token()).then(function (r) {
          view.setProperty("/profile/sources", (r.value || []).map(function (rec) {
            var rows = models.attributeRows(rec.attributes);
            return { id: rec.id, externalId: rec.externalId, dataProductId: rec.dataProductId,
              summary: rows.map(function (a) { return a.name + "=" + a.value; }).join(", ") };
          }));
        });
      }.bind(this), function (error) {
        this.showError(error);
        this.getRouter().navTo("profiles", {}, true);
      }.bind(this));
    },

    refreshAll: function () {
      this.load();
    },

    onOpenRun: function () {
      var run = this.getModel("view").getProperty("/profile/runId");
      if (run) {
        this.getRouter().navTo("run", { id: run });
      }
    },

    onOpenSource: function (event) {
      var row = event.getParameter("listItem").getBindingContext("view").getObject();
      this.getRouter().navTo("product", { id: row.dataProductId, tab: "records" });
    }
  });
});
