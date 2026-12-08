sap.ui.define([
  "uim/featureflags/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "uim/featureflags/model/models",
  "uim/featureflags/model/session"
], function (BaseController, Filter, FilterOperator, models, session) {
  "use strict";

  var HISTORY = 10;

  /**
   * Evaluation console: what does an instance serve to a caller (identifier
   * and attributes)? One flag or all flags of the instance, through the same
   * REST endpoint the SDKs use (POST /evaluate/{instance}); the call is shown
   * as curl. Evaluations count like those of applications.
   */
  return BaseController.extend("uim.featureflags.controller.Evaluate", {
    onInit: function () {
      this.attachPage("evaluate", "navEvaluate", "", function () {
        var view = this.getModel("view");
        if (!view.getProperty("/evaluation/instanceId")) {
          // the first instance once the select has its items
          var select = this.byId("evalInstance");
          var first = select.getItems()[0];
          if (first) {
            view.setProperty("/evaluation/instanceId", first.getKey());
          } else {
            select.getBinding("items").attachEventOnce("dataReceived", function () {
              var item = select.getItems()[0];
              if (item && !view.getProperty("/evaluation/instanceId")) {
                view.setProperty("/evaluation/instanceId", item.getKey());
                this.onInstanceChange();
              }
            }, this);
          }
        }
        this.onInstanceChange();
      });
    },

    /** The flags of the chosen instance in the combo box. */
    onInstanceChange: function () {
      var view = this.getModel("view");
      var instance = view.getProperty("/evaluation/instanceId");
      var binding = this.byId("evalFlag").getBinding("items");
      binding.filter(instance ? [new Filter("instanceId", FilterOperator.EQ, instance)] : []);
      if (binding.isSuspended()) {
        binding.resume();
      }
      view.setProperty("/evaluation/flagName", "");
      this.updateCurl();
    },

    /** The request body of the evaluation API. */
    body: function () {
      var e = this.getModel("view").getProperty("/evaluation");
      var attributes = {};
      models.attributes(e.attributes).forEach(function (a) {
        var i = a.indexOf("=");
        attributes[a.substring(0, i)] = a.substring(i + 1);
      });
      var body = { identifier: (e.identifier || "").trim(), attributes: attributes };
      if (e.flagName) {
        body.flags = [e.flagName];
      }
      return body;
    },

    url: function () {
      var instance = this.getModel("view").getProperty("/evaluation/instanceId") || "{instance}";
      return this.apiRoot() + "/evaluate/" + encodeURIComponent(instance);
    },

    /** The call as curl (the token is left out). */
    updateCurl: function () {
      var view = this.getModel("view");
      var auth = this.getModel("session").getProperty("/loginRequired") ? " \\\n  -H 'Authorization: Bearer <token>'" : "";
      view.setProperty("/evaluation/curl", "curl -X POST '" + window.location.origin + this.url() + "'" + auth
        + " \\\n  -H 'Content-Type: application/json' \\\n  -d '" + JSON.stringify(this.body()) + "'");
    },

    onEvaluate: function () {
      var view = this.getModel("view");
      var e = view.getProperty("/evaluation");
      if (!e.instanceId) {
        this.toast("requiredMissing");
        return;
      }
      this.updateCurl();
      var body = this.body();
      this.setBusy(true);
      session.post(this.url(), body, this.token()).then(function (r) {
        view.setProperty("/evaluation/results", r.results || []);
        var history = [{ title: (e.flagName || this.text("allFlags")) + " · " + (body.identifier || "—"),
          description: models.attributes(e.attributes).join(", "), time: this.formatter.dateTime(new Date()),
          state: { instanceId: e.instanceId, flagName: e.flagName, identifier: e.identifier, attributes: e.attributes } }]
          .concat(view.getProperty("/evaluation/history") || []).slice(0, HISTORY);
        view.setProperty("/evaluation/history", history);
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    onClear: function () {
      var view = this.getModel("view");
      view.setProperty("/evaluation/identifier", "");
      view.setProperty("/evaluation/attributes", "");
      view.setProperty("/evaluation/results", []);
      this.updateCurl();
    },

    /** A former evaluation: its input again. */
    onReplay: function (event) {
      var state = event.getSource().getBindingContext("view").getProperty("state");
      var view = this.getModel("view");
      var instanceChanged = state.instanceId !== view.getProperty("/evaluation/instanceId");
      view.setProperty("/evaluation/instanceId", state.instanceId);
      if (instanceChanged) {
        this.onInstanceChange();
      }
      ["flagName", "identifier", "attributes"].forEach(function (name) {
        view.setProperty("/evaluation/" + name, state[name]);
      });
      this.onEvaluate();
    },

    onOpenResult: function (event) {
      var row = event.getSource().getBindingContext("view").getObject();
      if (row.flagId) {
        this.getRouter().navTo("flag", { id: row.flagId });
      }
    },

    /** "Rule matched", "Default variation" … */
    reasonText: function (reason) {
      return this.formatter.enumText.call(this, "reason_" + reason);
    }
  });
});
