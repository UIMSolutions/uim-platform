sap.ui.define([
  "uim/servicemanager/controller/BaseController",
  "sap/m/MessageBox"
], function (BaseController, MessageBox) {
  "use strict";

  var ADMIN_TABLES = ["usersTable", "rolesTable", "logsTable"];

  /**
   * Identity and access management: users, roles, the tenants (in the
   * provider tenant: onboarding, plan, quotas, suspension) and the audit
   * log. The tables are only resumed for administrators (others would get 403).
   */
  return BaseController.extend("uim.servicemanager.controller.Admin", {
    onInit: function () {
      this.attachPage("admin", "navAdmin", "users", function () {
        if (!this.getModel("session").getProperty("/isAdmin")) {
          return;
        }
        this.resumeTables(ADMIN_TABLES);
        if (this.getModel("session").getProperty("/isProvider")) {
          this.resumeTables(["tenantsTable"]);
        }
        this.onLogFilter(); // a notification may have set the category
        this.applyQueries(["usersTable", "tenantsTable"]); // a search hit may have set the term
      });
    },

    // ── users ─────────────────────────────────────────────────────────────
    onLockUser: function () {
      var context = this.selected("usersTable");
      if (!context) {
        return;
      }
      context.setProperty("locked", true).then(function () {
        this.toast("userLocked", [context.getProperty("id")]);
        this.refreshAll();
      }.bind(this), function (error) {
        context.getBinding().resetChanges();
        this.showError(error);
      }.bind(this));
    },

    /** Unlock also clears a temporary lock after failed logins. */
    onUnlockUser: function () {
      var context = this.selected("usersTable");
      if (!context) {
        return;
      }
      this.invokeAction("UnlockUser", { id: context.getProperty("id") }).then(function (r) {
        this.toast("userUnlocked", [r.id]);
      }.bind(this), this.showError.bind(this));
    },

    // ── tenants ───────────────────────────────────────────────────────────
    /** Suspend or activate the selected tenant (the users of a suspended tenant cannot sign in). */
    onTenantStatus: function (event) {
      var status = event.getSource().data("status");
      var row = this.selectedObject("tenantsTable");
      if (!row) {
        return;
      }
      var run = function () {
        this.setBusy(true);
        this.patchEntity("Tenants", row.id, { status: status }).then(function () {
          this.toast("statusChanged", [row.name || row.id, this.formatter.enumText.call(this, status)]);
          this.refreshAll();
        }.bind(this), this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
      }.bind(this);
      if (status === "suspended") {
        this.confirm("confirmSuspend", [row.name || row.id]).then(run);
      } else {
        run();
      }
    },

    // ── audit log ─────────────────────────────────────────────────────────
    onLogFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("logsTable", this.eqFilters({
        severity: view.getProperty("/logSeverity"),
        category: view.getProperty("/logCategory")
      }));
    },

    onLogDetails: function (event) {
      var item = event.getParameter("listItem") || event.getSource().getSelectedItem();
      if (!item) {
        return;
      }
      var e = item.getBindingContext().getObject();
      var text = [
        this.text("colTime") + ": " + this.formatter.dateTime(e.createdAt),
        this.text("colUser") + ": " + e.actor,
        this.text("colEvent") + ": " + e.eventType,
        this.text("colSubject") + ": " + e.subject,
        "",
        e.message,
        "",
        this.formatter.prettyJson(e.details)
      ].join("\n");
      MessageBox.show(text, { title: this.text("logEntry"), icon: e.severity === "info" ? MessageBox.Icon.INFORMATION
        : MessageBox.Icon.WARNING, contentWidth: "36rem" });
      item.setSelected(false);
    },

    onPurgeLogs: function () {
      this.confirm("confirmPurge").then(function () {
        this.invokeAction("PurgeLogs", {}).then(function (r) {
          this.toast("purged", [r.entries]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
