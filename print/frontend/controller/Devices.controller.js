sap.ui.define([
  "uim/print/controller/BaseController",
  "sap/ui/core/Fragment"
], function (BaseController, Fragment) {
  "use strict";

  /** Printers (status: Operate) and print clients (tokens: Manage). */
  return BaseController.extend("uim.print.controller.Devices", {
    onInit: function () {
      this.attachPage("devices", "navDevices", "printers");
    },

    onPrinterStatus: function (event) {
      var row = this.selectedObject("printersTable");
      var status = event.getParameter("item").getKey();
      if (row) {
        this.invokeAction("SetPrinterStatus", { id: row.id, status: status }).then(function (r) {
          this.toast("printerStatusSet", [r.name, this.formatter.enumText.call(this, r.status)]);
        }.bind(this), this.showError.bind(this));
      }
    },

    /** Issue a client token (the old one stops working) and show it once. */
    onIssueToken: function () {
      var row = this.selectedObject("clientsTable");
      if (!row) {
        return;
      }
      var issue = function () {
        this.invokeAction("IssueClientToken", { id: row.id }).then(function (r) {
          this.getModel("view").setProperty("/token", { clientId: r.clientId, token: r.token });
          if (!this._tokenDialog) {
            this._tokenDialog = Fragment.load({ id: this.getView().getId(), name: "uim.print.fragment.TokenDialog", controller: this })
              .then(function (dialog) {
                this.getView().addDependent(dialog);
                return dialog;
              }.bind(this));
          }
          this._tokenDialog.then(function (dialog) { dialog.open(); });
        }.bind(this), this.showError.bind(this));
      }.bind(this);
      if (row.hasToken) {
        this.confirm("confirmRenewToken", [row.name]).then(issue);
      } else {
        issue();
      }
    },

    onCopyToken: function () {
      var token = this.getModel("view").getProperty("/token/token");
      if (navigator.clipboard) {
        navigator.clipboard.writeText(token).then(function () {
          this.toast("tokenCopied");
        }.bind(this));
      }
    },

    onCloseToken: function () {
      this.getModel("view").setProperty("/token", { clientId: "", token: "" }); // shown once
      this._tokenDialog.then(function (dialog) { dialog.close(); });
    }
  });
});
