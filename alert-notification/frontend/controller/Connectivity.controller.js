sap.ui.define([
  "uim/alertnotification/controller/BaseController",
  "sap/ui/core/Fragment",
  "sap/ui/model/json/JSONModel"
], function (BaseController, Fragment, JSONModel) {
  "use strict";

  /**
   * Connectivity: the bindings of applications to instances (Operate) with
   * their generated credentials, and the IP access rules of the instances
   * (Provision). Credentials are shown on request only and never listed.
   */
  return BaseController.extend("uim.alertnotification.controller.Connectivity", {
    onInit: function () {
      this._credentials = new JSONModel({});
      this.attachPage("connectivity", "navConnectivity", "bindings", function () {
        this.onBindingFilter();
        this.onRuleFilter();
      });
    },

    onBindingFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("bindingsTable", this.eqFilters({
        status: view.getProperty("/bindingStatus"),
        instanceId: view.getProperty("/bindingInstance")
      }));
    },

    onClearBindingFilters: function () {
      this.resetFilters({ bindingStatus: "", bindingInstance: "" }, this.onBindingFilter);
    },

    onRuleFilter: function () {
      this.applyFilters("rulesTable", this.eqFilters({ instanceId: this.getModel("view").getProperty("/ruleInstance") }));
    },

    /** New bindings and rules belong to the instance of the filter. */
    dialogPrefill: function (key) {
      var view = this.getModel("view");
      var instance = key === "binding" ? view.getProperty("/bindingInstance")
        : key === "accessRule" ? view.getProperty("/ruleInstance") : "";
      return instance ? { instanceId: instance } : {};
    },

    /** An active binding past its expiry is shown as expired. */
    bindingStatusText: function (status, usable) {
      return status === "active" && !usable ? this.text("expired") : this.formatter.enumText.call(this, status);
    },

    /** "revoked on …", the expiry or "never". */
    expiryText: function (revokedAt, expiresAt) {
      if (revokedAt) {
        return this.text("revokedOn", [this.formatter.dateTime(revokedAt)]);
      }
      return expiresAt ? this.formatter.dateTime(expiresAt) : this.text("never");
    },

    // ── credentials ────────────────────────────────────────────────────────
    onCredentials: function () {
      var row = this.selectedObject("bindingsTable");
      if (row) {
        this.invokeAction("ShowBindingCredentials", { id: row.id }).then(this.showCredentials.bind(this, "credentialsOf"),
          this.showError.bind(this));
      }
    },

    /** A new password; the old one stops working at once. */
    onRotate: function () {
      var row = this.selectedObject("bindingsTable");
      if (!row) {
        return;
      }
      this.confirm("confirmRotate", [row.name]).then(function () {
        this.invokeAction("RotateBindingCredentials", { id: row.id }).then(this.showCredentials.bind(this, "rotatedOf"),
          this.showError.bind(this));
      }.bind(this));
    },

    onRevoke: function () {
      var row = this.selectedObject("bindingsTable");
      if (!row) {
        return;
      }
      this.confirm("confirmRevoke", [row.name]).then(function () {
        this.invokeAction("RevokeBinding", { id: row.id }).then(function () {
          this.toast("revoked", [row.name]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    showCredentials: function (titleKey, credentials) {
      this._credentials.setData(Object.assign({ title: this.text(titleKey, [credentials.bindingId]) }, credentials));
      if (!this._credentialsDialog) {
        this._credentialsDialog = Fragment.load({ id: this.getView().getId(), name: "uim.alertnotification.fragment.CredentialsDialog",
          controller: this }).then(function (dialog) {
          dialog.setModel(this._credentials, "credentials");
          this.getView().addDependent(dialog);
          return dialog;
        }.bind(this));
      }
      this._credentialsDialog.then(function (dialog) { dialog.open(); });
    },

    /** The password leaves the dialog only by an explicit copy. */
    onCopyUri: function () {
      var uri = this._credentials.getProperty("/uri");
      if (navigator.clipboard) {
        navigator.clipboard.writeText(uri).then(function () { this.toast("copied"); }.bind(this));
      }
    },

    onCloseCredentials: function () {
      this._credentials.setData({});
      this._credentialsDialog.then(function (dialog) { dialog.close(); });
    },

    // ── access check ───────────────────────────────────────────────────────
    onCheckAccess: function () {
      this.openDialog("checkAccess", { instanceId: this.getModel("view").getProperty("/ruleInstance") });
    },

    /** Result of CheckAccess: allowed or denied, and why (the dialog stays open for the next address). */
    showAccessDecision: function (d) {
      var reason = d.ruleId ? this.text("reason_rule", [d.ruleId]) : this.text("reason_" + d.reason);
      this.getModel("view").setProperty("/form/checkAccess/result", {
        allowed: d.allowed,
        text: this.text(d.allowed ? "accessAllowed" : "accessDenied", [d.address]) + " " + reason
      });
    }
  });
});
