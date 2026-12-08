sap.ui.define([
  "uim/featureflags/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "uim/featureflags/model/models"
], function (BaseController, Filter, FilterOperator, models) {
  "use strict";

  var FLAG_SELECT = "id,instanceId,instanceName,name,description,type,state,enabled,variations,defaultVariation,offVariation,"
    + "expiresAt,temporary,expired,owner,labels,labelsText,ruleCount,evaluationCount,lastEvaluatedAt,updatedAt,updatedBy";

  /**
   * One flag: header with state and switch (Toggle), variations (which is
   * the default, which the off variation, how many rules serve it), a quick
   * test (Evaluate) and its targeting rules in evaluation order (Configure).
   */
  return BaseController.extend("uim.featureflags.controller.FlagDetail", {
    onInit: function () {
      this.attachPage("flag", "flagTitle", "", function (tab, args) {
        this.showFlag(args.id);
      }, "flags");
      this.byId("rulesTable").attachUpdateFinished(this.updateVariationRows, this);
    },

    showFlag: function (id) {
      var view = this.getModel("view");
      if (id !== this._flagId) {
        view.setProperty("/detail", {});
        view.setProperty("/test", { identifier: "", attributes: "", text: "", type: "None" });
      }
      this._flagId = id;
      if (this._flagBinding) {
        this._flagBinding.destroy();
      }
      this._flagBinding = this.getModel().bindContext(models.entityPath("Flags", id), null, { $select: FLAG_SELECT });
      this.applyFilters("rulesTable", [new Filter("flagId", FilterOperator.EQ, id)]);
      return this.loadFlag();
    },

    /** Read the flag into the view model (the header binds to /detail). */
    loadFlag: function () {
      var view = this.getModel("view");
      var binding = this._flagBinding;
      if (!binding) {
        return Promise.resolve();
      }
      return binding.getBoundContext().requestObject().then(function (flag) {
        if (binding !== this._flagBinding || !flag) {
          return;
        }
        view.setProperty("/detail", Object.assign({}, flag));
        view.setProperty("/pageTitle", flag.name);
        this.updateVariationRows();
      }.bind(this), function (error) {
        view.setProperty("/detail", {});
        this.showError(error);
        if (error.status === 404) {
          this.getRouter().navTo("flags", {}, true);
        }
      }.bind(this));
    },

    /** Everything bound to OData plus the flag of the header. */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.loadFlag();
    },

    /** Variations with their roles: default, off and the number of rules that serve them. */
    updateVariationRows: function () {
      var view = this.getModel("view");
      var flag = view.getProperty("/detail") || {};
      var served = {};
      this.byId("rulesTable").getItems().forEach(function (item) {
        var context = item.getBindingContext();
        var variation = context && context.getProperty("variation");
        if (variation !== undefined) {
          served[variation] = (served[variation] || 0) + 1;
        }
      });
      view.setProperty("/detail/variationRows", (flag.variations || []).map(function (v) {
        return { value: v, isDefault: v === flag.defaultVariation, isOff: v === flag.offVariation, rules: served[v] || 0 };
      }));
    },

    expiryText: function (value) {
      return value ? this.formatter.date(value) : this.text("permanent");
    },

    lastEvaluationText: function (value) {
      return value ? this.formatter.relativeTime(value) : this.text("never");
    },

    // ── flag ──────────────────────────────────────────────────────────────
    flag: function () {
      return this.getModel("view").getProperty("/detail");
    },

    onToggle: function (event) {
      var source = event.getSource();
      var flag = this.flag();
      this.setFlagState(flag, event.getParameter("state") ? "enabled" : "disabled").catch(function () {
        source.setState(flag.state === "enabled");
      });
    },

    onEditFlag: function () {
      this.editRow("flag", this.flag());
    },

    onCopy: function () {
      this.openCopy(this.flag());
    },

    onArchive: function () {
      var flag = this.flag();
      this.changeFlagState(flag, flag.state === "archived" ? "restore" : "archived");
    },

    /** Deletes the flag and its rules; back to the list. */
    onDeleteFlag: function () {
      var flag = this.flag();
      this.confirm("confirmDeleteFlag", [flag.name, flag.ruleCount || 0]).then(function () {
        var context = this._flagBinding.getBoundContext();
        this.setBusy(true);
        return context.delete().then(function () {
          this.toast("deleted");
          this._flagId = null;
          this._flagBinding.destroy();
          this._flagBinding = null;
          this.getModel().refresh();
          this.getRouter().navTo("flags", {}, true);
        }.bind(this), this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
      }.bind(this));
    },

    onBackToFlags: function () {
      this.getRouter().navTo("flags");
    },

    onInstanceFlags: function () {
      this.showFlags({ flagInstance: this.flag().instanceId });
    },

    // ── rules ─────────────────────────────────────────────────────────────
    /** New and edited rules belong to this flag and serve one of its variations. */
    dialogPrefill: function (key) {
      var flag = this.flag();
      if (key !== "rule") {
        return {};
      }
      return { flagId: flag.id, flagType: flag.type, variation: flag.defaultVariation === flag.offVariation
        ? (flag.variations || [])[0] : flag.defaultVariation,
        variationList: (flag.variations || []).map(function (v) { return { key: v }; }) };
    },

    /** Edit keeps the variation of the rule (the prefill only offers the list). */
    editRow: function (dialog, row, extra) {
      if (dialog === "rule" && extra) {
        delete extra.variation;
      }
      return BaseController.prototype.editRow.call(this, dialog, row, extra);
    },

    onToggleRule: function (event) {
      var source = event.getSource();
      var context = source.getBindingContext();
      var enabled = event.getParameter("state");
      context.setProperty("enabled", enabled).then(function () {
        this.toast(enabled ? "ruleEnabled" : "ruleDisabled", [context.getProperty("name")]);
        this.loadFlag();
      }.bind(this), function (error) {
        context.getBinding().resetChanges();
        source.setState(!enabled);
        this.showError(error);
      }.bind(this));
    },

    // ── quick test ────────────────────────────────────────────────────────
    /** Evaluate this flag for an identifier and attributes (counts as an evaluation). */
    onTest: function () {
      var view = this.getModel("view");
      var flag = this.flag();
      var test = view.getProperty("/test");
      this.invokeAction("EvaluateFlag", { instanceId: flag.instanceId, flagName: flag.name,
        identifier: test.identifier.trim(), attributes: models.attributes(test.attributes) }).then(function (r) {
        view.setProperty("/test/type", r.reason === "rule" ? "Success" : r.reason === "default" ? "Information" : "Warning");
        view.setProperty("/test/text", this.text("evaluationResult", [r.variation, this.formatter.enumText.call(this,
          "reason_" + r.reason), r.ruleName || "—"]));
        this.loadFlag();
      }.bind(this), this.showError.bind(this));
    }
  });
});
