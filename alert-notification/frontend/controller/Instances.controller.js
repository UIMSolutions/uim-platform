sap.ui.define([
  "uim/alertnotification/controller/BaseController",
  "sap/m/MessageBox"
], function (BaseController, MessageBox) {
  "use strict";

  /**
   * Service instances (create, change, delete: Provision; status and flush:
   * Operate) and the plans of the catalog (Configure). Instances can be
   * filtered by status, plan and hyperscaler; a row leads to its keys.
   */
  return BaseController.extend("uim.alertnotification.controller.Instances", {
    onInit: function () {
      this.attachPage("instances", "navInstances", "instances", function () {
        this.onInstanceFilter();
        this.onPlanFilter();
      });
    },

    onInstanceFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("instancesTable", this.eqFilters({
        status: view.getProperty("/instanceStatus"),
        planId: view.getProperty("/instancePlan"),
        hyperscaler: view.getProperty("/instanceHyperscaler")
      }));
    },

    onClearInstanceFilters: function () {
      this.resetFilters({ instanceStatus: "", instancePlan: "", instanceHyperscaler: "" }, this.onInstanceFilter);
    },

    onPlanFilter: function () {
      this.applyFilters("plansTable", this.eqFilters({ status: this.getModel("view").getProperty("/planStatus") }));
    },

    /** Row press or button: the instances of the plan. */
    onShowPlanInstances: function (event) {
      var row = this.pressedRow(event, "plansTable");
      if (row) {
        this.resetFilters({ instanceStatus: "", instancePlan: row.id, instanceHyperscaler: "" }, this.onInstanceFilter);
        this.getRouter().navTo("instances", { tab: "instances" });
      }
    },

    /** Row press or button: the keys of the instance (data page). */
    onShowKeys: function (event) {
      var row = this.pressedRow(event, "instancesTable");
      if (row) {
        var view = this.getModel("view");
        view.setProperty("/keyInstance", row.id);
        view.setProperty("/keyType", "");
        this.getRouter().navTo("data", { tab: "keys" });
      }
    },

    /** Endpoint and configuration of the selected instance. */
    onInstanceDetails: function () {
      var r = this.selectedObject("instancesTable");
      if (!r) {
        return;
      }
      var f = this.formatter;
      var yes = this.text("yes");
      var no = this.text("no");
      var lines = [
        this.text("colEndpoint") + ": " + (f.endpoint(r.host, r.port) || "—"),
        this.text("colPlan") + ": " + r.planName,
        this.text("colRegion") + ": " + f.location(r.region, r.hyperscaler),
        "Redis: " + r.redisVersion,
        this.text("colMemory") + ": " + f.memoryUsage(r.usedMemoryKb, r.memoryMb) + " (" + f.percentText(r.memoryUsagePercent) + ")",
        this.text("colMaxConnections") + ": " + f.count(r.maxConnections),
        this.text("colMaxMemoryPolicy") + ": " + r.maxMemoryPolicy,
        this.text("colPersistence") + ": " + f.enumText.call(this, r.persistenceMode),
        "TLS: " + (r.tlsEnabled ? yes : no) + " · HA: " + (r.haEnabled ? yes : no),
        this.text("colTimeout") + ": " + (r.timeoutSeconds ? r.timeoutSeconds + " s" : "—"),
        this.text("colBackup") + ": " + (r.backupEnabled
          ? this.text("backupSchedule", [r.backupIntervalHours, r.backupRetentionDays]) : no),
        "",
        this.text("colKeys") + ": " + f.count(r.keyCount) + " · " + this.text("colHitRate") + ": " +
          f.percentText(r.hitRatePercent) + " (" + f.count(r.hits) + " / " + f.count(r.misses) + ")",
        this.text("colEvicted") + ": " + f.count(r.evictedKeys) + " · " + this.text("colExpired") + ": " + f.count(r.expiredKeys),
        this.text("colProvisioned") + ": " + (f.dateTime(r.provisionedAt) || "—")
      ];
      MessageBox.information(lines.join("\n"), { title: r.name, contentWidth: "32rem" });
    },

    /** Remove every key of a running instance. */
    onFlush: function () {
      var row = this.selectedObject("instancesTable");
      if (!row) {
        return;
      }
      this.confirm("confirmFlush", [row.name]).then(function () {
        this.invokeAction("FlushInstance", { id: row.id }).then(function (r) {
          this.toast("flushed", [r.entries, row.name]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    /** New instances use the plan of the plan filter. */
    dialogPrefill: function (key) {
      var plan = this.getModel("view").getProperty("/instancePlan");
      return key === "instance" && plan ? { planId: plan } : {};
    }
  });
});
