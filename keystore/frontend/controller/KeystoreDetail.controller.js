sap.ui.define([
  "uim/keystore/controller/BaseController",
  "uim/keystore/model/models",
  "uim/keystore/model/session",
  "sap/m/MessageBox"
], function (BaseController, models, session, MessageBox) {
  "use strict";

  /**
   * One keystore: its key entries (certificates and keys with their
   * validity), the stored passwords that open it, the file details and a
   * preview of what the lookup hands an application. Edit, entries,
   * enable / disable and delete need Manage; download, lookup and showing
   * a password need Lookup.
   */
  return BaseController.extend("uim.keystore.controller.KeystoreDetail", {
    onInit: function () {
      this.attachPage("keystore", "keystoreTitle", "entries", function (tab, args) {
        var path = models.entityPath("Keystores", args.id);
        var view = this.getModel("view");
        if (this._path !== path) {
          view.setProperty("/lookup", null);
          view.setProperty("/detailEntries", []);
          view.setProperty("/detailPasswords", []);
        }
        this._id = args.id;
        this._path = path;
        this.getView().bindElement({
          path: path,
          parameters: { $select: "accountId,applicationId,subscriptionId,hasPassword,fingerprint,sizeBytes,fileEntries" },
          events: {
            dataReceived: function (event) {
              if (event.getParameter("error")) {
                this.showError(event.getParameter("error"));
              }
              this.updateHeader();
            }.bind(this)
          }
        });
        this.updateHeader();
        this.loadChildren();
        if (tab === "lookup" && !view.getProperty("/lookup") && this.getModel("session").getProperty("/canLookup")) {
          this.onRunLookup();
        }
      }, "keystores");
    },

    /** Shell title. */
    updateHeader: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      context.requestObject().then(function (k) {
        if (k) {
          this.getModel("view").setProperty("/pageTitle", k.name);
        }
      }.bind(this)).catch(function () { /* shown by dataReceived */ });
    },

    /** Entries and passwords of the keystore through the REST API (complete rows, no paging). */
    loadChildren: function () {
      var view = this.getModel("view");
      var root = this.apiRoot() + "/keystores/" + encodeURIComponent(this._id);
      session.get(root + "/entries?$orderby=alias", this.token()).then(function (r) {
        view.setProperty("/detailEntries", r.resources || []);
      }, function () {
        view.setProperty("/detailEntries", []);
      });
      session.get(root + "/passwords?$orderby=alias", this.token()).then(function (r) {
        view.setProperty("/detailPasswords", r.resources || []);
      }, function () {
        view.setProperty("/detailPasswords", []);
      });
    },

    /** After a dialog saved: the keystore and its children. */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      if (this._id) {
        this.loadChildren();
      }
    },

    current: function () {
      var context = this.getView().getBindingContext();
      return context ? context.getObject() : null;
    },

    onDetailTab: function (event) {
      this.getRouter().navTo("keystore", { id: this._id, tab: event.getParameter("key") }, true);
    },

    onRefreshDetail: function () {
      this.getView().getElementBinding().refresh();
      this.loadChildren();
    },

    onEditKeystore: function () {
      this.editEntity("keystore", this._path);
    },

    onDownload: function () {
      var k = this.current();
      if (k) {
        this.downloadKeystore(k.id, k.name);
      }
    },

    /** The lookup for this keystore on its own level: shows the resolution an application gets. */
    onRunLookup: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      context.requestObject().then(function (k) {
        var p = this.lookupPrefill(k);
        var parameters = { name: p.name, accountId: p.accountId };
        if (p.applicationId) {
          parameters.applicationId = p.applicationId;
        }
        if (p.subscriptionId) {
          parameters.subscriptionId = p.subscriptionId;
        }
        return this.invokeAction("ResolveKeystore", parameters).then(function (r) {
          this.showLookup(r);
          if (this.getModel("view").getProperty("/tab") !== "lookup") {
            this.getRouter().navTo("keystore", { id: k.id, tab: "lookup" }, true);
          }
        }.bind(this));
      }.bind(this)).catch(this.showError.bind(this));
    },

    onToggleStatus: function () {
      var k = this.current();
      if (!k) {
        return;
      }
      var status = k.status === "active" ? "disabled" : "active";
      this.setBusy(true);
      this.patchEntity("Keystores", k.id, { status: status }).then(function () {
        this.toast("statusChanged", [k.name, this.formatter.enumText.call(this, status)]);
        this.refreshAll();
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    onDeleteKeystore: function () {
      var context = this.getView().getBindingContext();
      var k = this.current();
      if (!context || !k) {
        return;
      }
      this.confirm("confirmDeleteKeystore", [k.name, k.entryCount || 0]).then(function () {
        return context.delete().then(function () {
          this.toast("deleted");
          this.getRouter().navTo("keystores", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    // ── entries ─────────────────────────────────────────────────────────────
    selectedEntry: function () {
      var item = this.byId("detailEntriesTable").getSelectedItem();
      if (!item) {
        this.toast("selectFirst");
        return null;
      }
      return item.getBindingContext("view").getObject();
    },

    onAddEntry: function () {
      this.openDialog("entry", { keystoreId: this._id });
    },

    onEditEntry: function () {
      var e = this.selectedEntry();
      if (e) {
        this.editEntity("entry", models.entityPath("KeyEntries", e.id));
      }
    },

    onDeleteEntry: function () {
      var e = this.selectedEntry();
      if (!e) {
        return;
      }
      this.confirm("confirmDelete", [e.alias]).then(function () {
        this.setBusy(true);
        return session.remove(this.serviceUrl(), models.entityPath("KeyEntries", e.id), this.token()).then(function () {
          this.toast("deleted");
          this.refreshAll();
        }.bind(this), this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
      }.bind(this));
    },

    /** Details of an entry (subject, issuer, serial number, fingerprint, validity). */
    onEntryDetails: function (event) {
      var e = event.getParameter("listItem").getBindingContext("view").getObject();
      MessageBox.information(this.formatter.entryDetails.call(this, e), { title: e.alias, contentWidth: "38rem" });
    },

    // ── passwords ───────────────────────────────────────────────────────────
    onAddPassword: function () {
      var k = this.current() || {};
      this.openDialog("keyPassword", { keystoreId: this._id, alias: (k.name || "").replace(/\.[^.]*$/, ""),
        accountId: k.accountId || "", applicationId: k.applicationId || "" });
    }
  });
});
