sap.ui.define([
  "uim/alertnotification/controller/BaseController",
  "sap/m/MessageBox"
], function (BaseController, MessageBox) {
  "use strict";

  /**
   * Data: the keys of the instances (Operate; reads count hits and misses,
   * writes may evict other keys by the policy of the instance) and their
   * backups (request, status: Operate; restore: Provision). The key table
   * is only resumed with Operate (others would get 403).
   */
  return BaseController.extend("uim.alertnotification.controller.Data", {
    onInit: function () {
      this.attachPage("data", "navData", "keys", function () {
        if (this.getModel("session").getProperty("/canOperate")) {
          this.onKeyFilter();
        }
        this.onBackupFilter();
      });
    },

    onKeyFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("keysTable", this.eqFilters({
        instanceId: view.getProperty("/keyInstance"),
        entryType: view.getProperty("/keyType")
      }));
    },

    onClearKeyFilters: function () {
      this.resetFilters({ keyInstance: "", keyType: "" }, this.onKeyFilter);
    },

    onBackupFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("backupsTable", this.eqFilters({
        status: view.getProperty("/backupStatus"),
        instanceId: view.getProperty("/backupInstance")
      }));
    },

    onClearBackupFilters: function () {
      this.resetFilters({ backupStatus: "", backupInstance: "" }, this.onBackupFilter);
    },

    /** New keys and backups belong to the instance of the filter. */
    dialogPrefill: function (key) {
      var view = this.getModel("view");
      var instance = key === "cacheEntry" ? view.getProperty("/keyInstance")
        : key === "backup" ? view.getProperty("/backupInstance") : "";
      return instance ? { instanceId: instance } : {};
    },

    /** GET of a key (row press or button): counts a hit, shows the value. */
    onLookup: function (event) {
      var item = event.getParameter && event.getParameter("listItem");
      var row = item ? item.getBindingContext().getObject() : this.selectedObject("keysTable");
      if (!row) {
        return;
      }
      this.invokeAction("LookupKey", { instanceId: row.instanceId, key: row.key }).then(function (e) {
        var lines = [
          this.text("colType") + ": " + this.formatter.enumText.call(this, e.entryType),
          this.text("colTtl") + ": " + this.formatter.ttl(e.remainingSeconds),
          this.text("colSize") + ": " + this.formatter.bytes(e.sizeBytes),
          this.text("colHits") + ": " + this.formatter.count(e.hits),
          "",
          this.formatter.prettyJson(e.value)
        ];
        MessageBox.information(lines.join("\n"), { title: e.key, contentWidth: "34rem" });
      }.bind(this), this.showError.bind(this));
    },

    /** Replace the keys of the instance by the snapshot of the backup. */
    onRestore: function () {
      var row = this.selectedObject("backupsTable");
      if (!row) {
        return;
      }
      this.confirm("confirmRestore", [row.description || row.id, row.instanceName]).then(function () {
        this.invokeAction("RestoreBackup", { id: row.id }).then(function (r) {
          this.toast("restored", [r.keyCount, r.instanceName || row.instanceName]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
