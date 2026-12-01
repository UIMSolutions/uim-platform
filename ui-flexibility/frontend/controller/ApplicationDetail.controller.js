sap.ui.define([
  "uim/uiflexibility/controller/BaseController",
  "uim/uiflexibility/model/session"
], function (BaseController, session) {
  "use strict";

  /**
   * One application: its versions (open draft, activate, discard), its
   * changes and variants in all layers, the caller's personalization and the
   * flex data a SAPUI5 app gets (optionally the draft preview).
   */
  return BaseController.extend("uim.uiflexibility.controller.ApplicationDetail", {
    onInit: function () {
      this.attachPage("application", "applicationTitle", "versions", function (tab, args) {
        var view = this.getModel("view");
        var changed = view.getProperty("/applicationId") !== args.id;
        view.setProperty("/applicationId", args.id);
        if (changed) {
          this.getView().bindElement({ path: "/Applications('" + args.id.replace(/'/g, "''") + "')" });
          view.setProperty("/layerFilter", "");
          view.setProperty("/flexData", { draft: false, text: "", etag: "", changes: 0, variants: 0, personalization: 0, busy: false });
          this.filterTables();
        }
        if (tab === "flexdata") {
          this.onLoadFlexData();
        }
      });
    },

    /** The tables show the content of this application only. */
    filterTables: function () {
      var id = this.getModel("view").getProperty("/applicationId");
      var user = this.getModel("session").getProperty("/user");
      var layer = this.getModel("view").getProperty("/layerFilter");
      this.applyFilters("versionsTable", this.eqFilters({ applicationId: id }));
      this.applyFilters("changesTable", this.eqFilters({ applicationId: id, layer: layer }));
      this.applyFilters("variantsTable", this.eqFilters({ applicationId: id }));
      // own settings only (administrators see everybody's through the admin pages)
      this.applyFilters("personalizationsTable", this.eqFilters({ applicationId: id, userId: user }));
    },

    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.getView().getElementBinding().refresh();
    },

    onLayerFilter: function () {
      this.filterTables();
    },

    /** Dialogs opened here belong to this application; key users adapt, end users personalize. */
    dialogPrefill: function (key) {
      var id = this.getModel("view").getProperty("/applicationId");
      var s = this.getModel("session");
      if (key === "change") {
        return { applicationId: id, layer: s.getProperty("/canAdapt") ? "CUSTOMER" : "USER" };
      }
      if (key === "variant") {
        return { applicationId: id, layer: s.getProperty("/canAdapt") ? "CUSTOMER" : "USER",
          visibility: s.getProperty("/canAdapt") ? "public" : "private" };
      }
      return { applicationId: id };
    },

    // ── versions ──────────────────────────────────────────────────────────
    onOpenDraft: function () {
      this.invokeAction("OpenDraft", { applicationId: this.getModel("view").getProperty("/applicationId") }).then(function (r) {
        this.toast("draftOpened", [r.changeCount, r.variantCount]);
      }.bind(this), this.showError.bind(this));
    },

    /** Activate the selected version, or the draft if nothing is selected. */
    onActivate: function () {
      var item = this.byId("versionsTable").getSelectedItem();
      var version = item ? item.getBindingContext().getObject() : null;
      var draftId = this.getView().getBindingContext().getProperty("draftVersionId");
      var id = version ? version.id : draftId;
      if (!id) {
        this.toast("noDraft");
        return;
      }
      var reactivate = version && version.status === "inactive";
      this.confirm(reactivate ? "confirmReactivate" : "confirmActivate", [version ? version.title : ""]).then(function () {
        this.invokeAction("ActivateVersion", { id: id }).then(function (r) {
          this.toast("activated", [r.versionNumber]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onDiscardDraft: function () {
      this.confirm("confirmDiscard").then(function () {
        this.invokeAction("DiscardDraft", { applicationId: this.getModel("view").getProperty("/applicationId") }).then(function (r) {
          this.toast("discarded", [r.changes, r.variants]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    // ── personalization ───────────────────────────────────────────────────
    onResetPersonalization: function () {
      this.confirm("confirmReset").then(function () {
        this.invokeAction("ResetPersonalization", { applicationId: this.getModel("view").getProperty("/applicationId") })
          .then(function (r) {
            this.toast("resetDone", [r.personalizations, r.changes, r.variants]);
          }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    // ── flex data ─────────────────────────────────────────────────────────
    /** GET /api/v1/flexibility/flex/data/{app}[?draft=true] — exactly what a SAPUI5 app loads. */
    onLoadFlexData: function () {
      var view = this.getModel("view");
      var id = view.getProperty("/applicationId");
      var url = "/api/v1/flexibility/flex/data/" + encodeURIComponent(id) + (view.getProperty("/flexData/draft") ? "?draft=true" : "");
      view.setProperty("/flexData/busy", true);
      session.get(url, this.token()).then(function (d) {
        view.setProperty("/flexData/text", JSON.stringify(d, null, 2));
        view.setProperty("/flexData/etag", d.etag);
        view.setProperty("/flexData/changes", d.changes.length);
        view.setProperty("/flexData/variants", d.variants.length);
        view.setProperty("/flexData/personalization", d.personalization.length);
      }, this.showError.bind(this)).finally(function () {
        view.setProperty("/flexData/busy", false);
      });
    }
  });
});
