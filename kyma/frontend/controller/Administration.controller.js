sap.ui.define([
  "uim/kyma/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/ui/model/json/JSONModel",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "uim/kyma/model/api"
], function (BaseController, Filter, FilterOperator, JSONModel, MessageBox, MessageToast, api) {
  "use strict";

  var TABLES = { users: "userTable", roles: "roleTable", tenants: "tenantTable" };

  /** Users, roles and tenants. What is allowed is decided by the backend; the views only hide what cannot work. */
  return BaseController.extend("uim.kyma.controller.Administration", {

    onInit: function () {
      this.getView().setModel(new JSONModel({ section: "users", busy: false, users: [], roles: [], tenants: [], scopes: [],
        selected: {}, draft: {}, initial: {} }), "admin");
      this.getRouter().getRoute("administration").attachPatternMatched(this._onRouteMatched, this);
    },

    _onRouteMatched: function (oEvent) {
      var oSession = this.getModel("session");
      var sFirst = oSession.getProperty("/canMaintainUsers") ? "users" : "tenants";
      var sSection = oEvent.getParameter("arguments").section || sFirst;
      var bAllowed = oSession.getProperty(sSection === "tenants" ? "/canMaintainTenants" : "/canMaintainUsers");
      if (!TABLES[sSection] || !bAllowed) {
        if (oSession.getProperty("/canAdministrate") && sSection !== sFirst) {
          this.getRouter().navTo("administration", { section: sFirst }, true);
        } else {
          this.onClose();
        }
        return;
      }
      this.getModel("admin").setProperty("/section", sSection);
      this.onRefresh();
    },

    onSectionSelect: function (oEvent) {
      this.getRouter().navTo("administration", { section: oEvent.getParameter("key") }, true);
    },

    onClose: function () {
      this.getRouter().navTo("main", { tab: "overview" });
    },

    /** Read everything the caller may maintain. */
    onRefresh: function () {
      var oModel = this.getModel("admin");
      var oSession = this.getModel("session");
      var read = function (sWhat, fnMap) {
        return api.get("admin/" + sWhat).then(function (oResult) {
          oModel.setProperty("/" + sWhat, fnMap ? oResult.items.map(fnMap) : oResult.items);
        });
      };
      var aReads = [];
      if (oSession.getProperty("/canMaintainUsers")) {
        aReads.push(read("users"), read("roles"), read("scopes", function (sScope) {
          return { key: sScope, text: this.getTextOr("scope_" + sScope, sScope) };
        }.bind(this)));
      }
      if (oSession.getProperty("/canMaintainTenants")) {
        aReads.push(read("tenants"));
      }
      oModel.setProperty("/busy", true);
      return Promise.all(aReads).then(function () {
        Object.keys(TABLES).forEach(function (sWhat) {
          this.byId(TABLES[sWhat]).removeSelections(true);
        }, this);
        oModel.setProperty("/selected", {});
      }.bind(this)).catch(this.showError.bind(this)).finally(function () {
        oModel.setProperty("/busy", false);
      });
    },

    onSelectionChange: function (oEvent) {
      var oContext = oEvent.getParameter("listItem").getBindingContext("admin");
      var oModel = this.getModel("admin");
      oModel.setProperty("/selected/" + oModel.getProperty("/section"), oContext.getObject());
    },

    onFilter: function (sTable, oEvent) {
      var sValue = oEvent.getParameter("newValue").trim();
      var aFields = sTable === "userTable" ? ["id", "displayName", "email"] : ["id", "name"];
      this.byId(sTable).getBinding("items").filter(sValue ? new Filter({
        and: false,
        filters: aFields.map(function (sField) { return new Filter(sField, FilterOperator.Contains, sValue); })
      }) : []);
    },

    userStatus: function (bLocked, bTemporarily, bInitial) {
      return this.getText(bLocked ? "userLocked" : bTemporarily ? "userTemporarilyLocked"
        : bInitial ? "userInitial" : "userActive");
    },

    /** Delivered roles are translated, own roles show what was entered. */
    roleDescription: function (sId, bBuiltIn, sDescription) {
      return bBuiltIn ? this.getTextOr("role_" + sId, sDescription) : sDescription;
    },

    _selected: function () {
      var oModel = this.getModel("admin");
      return oModel.getProperty("/selected/" + oModel.getProperty("/section"));
    },

    _edit: function (sDialog, oDraft) {
      this.getModel("admin").setProperty("/draft", Object.assign({ error: "" }, JSON.parse(JSON.stringify(oDraft))));
      this.openDialog(sDialog);
    },

    /** Save the draft of a dialog; an error is shown in the dialog. */
    _save: function (sDialogId, sPath, bNew, sId, oPayload) {
      return (bNew ? api.post(sPath, oPayload) : api.patch(sPath + "/" + encodeURIComponent(sId), oPayload)).then(function (oResult) {
        this.byId(sDialogId).close();
        this.getModel("admin").setProperty("/draft", {});
        MessageToast.show(this.getText("saved"));
        this.onRefresh();
        return oResult;
      }.bind(this)).catch(function (oError) {
        this.getModel("admin").setProperty("/draft/error", this.errorText(oError));
        return null;
      }.bind(this));
    },

    /** Generated passwords are shown exactly once. */
    _showInitialPassword: function (sUser, sPassword) {
      this.getModel("admin").setProperty("/initial", { text: this.getText("initialPasswordText", [sUser]), password: sPassword });
      this.openDialog("InitialPasswordDialog").then(function (oDialog) {
        oDialog.attachEventOnce("afterClose", function () {
          this.getModel("admin").setProperty("/initial", {});
        }, this);
      }.bind(this));
    },

    // ── Users ───────────────────────────────────────────────────────────

    onCreateUser: function () {
      this._edit("UserDialog", { isNew: true, id: "", displayName: "", email: "", password: "", roles: [],
        language: this.getModel("ui").getProperty("/preferences/language") });
    },

    onEditUser: function () {
      this._edit("UserDialog", this._selected());
    },

    onSaveUser: function () {
      var o = this.getModel("admin").getProperty("/draft");
      var oPayload = { displayName: o.displayName, email: o.email, language: o.language, roles: o.roles };
      if (o.isNew) {
        oPayload.id = o.id.trim();
        oPayload.password = o.password;
      } else {
        oPayload.locked = o.locked;
      }
      this._save("userDialog", "admin/users", o.isNew, o.id, oPayload).then(function (oUser) {
        if (oUser && o.isNew && !o.password) {
          this._showInitialPassword(oUser.id, oUser.initialPassword);
        }
      }.bind(this));
    },

    onResetPassword: function () {
      var oUser = this._selected();
      MessageBox.confirm(this.getText("confirmReset", [oUser.id]), {
        onClose: function (sAction) {
          if (sAction !== MessageBox.Action.OK) {
            return;
          }
          api.post("admin/users/" + encodeURIComponent(oUser.id) + "/password").then(function (oResult) {
            this._showInitialPassword(oUser.id, oResult.initialPassword);
            this.onRefresh();
          }.bind(this)).catch(this.showError.bind(this));
        }.bind(this)
      });
    },

    onUnlockUser: function () {
      api.post("admin/users/" + encodeURIComponent(this._selected().id) + "/unlock")
        .then(this.onRefresh.bind(this)).catch(this.showError.bind(this));
    },

    // ── Roles ───────────────────────────────────────────────────────────

    onCreateRole: function () {
      this._edit("RoleDialog", { isNew: true, id: "", name: "", description: "", scopes: ["KymaViewer"] });
    },

    onEditRole: function () {
      this._edit("RoleDialog", this._selected());
    },

    onSaveRole: function () {
      var o = this.getModel("admin").getProperty("/draft");
      this._save("roleDialog", "admin/roles", o.isNew, o.id,
        { id: o.id.trim(), name: o.name, description: o.description, scopes: o.scopes });
    },

    // ── Tenants ─────────────────────────────────────────────────────────

    onCreateTenant: function () {
      this._edit("TenantDialog", { isNew: true, withAdmin: this.getModel("session").getProperty("/builtIn"),
        id: "", name: "", adminUser: "admin", adminPassword: "" });
    },

    onRenameTenant: function () {
      this._edit("TenantDialog", this._selected());
    },

    onSaveTenant: function () {
      var o = this.getModel("admin").getProperty("/draft");
      var oPayload = o.isNew ? { id: o.id.trim(), name: o.name, adminUser: o.adminUser, adminPassword: o.adminPassword } : { name: o.name };
      this._save("tenantDialog", "admin/tenants", o.isNew, o.id, oPayload).then(function (oTenant) {
        if (oTenant && o.withAdmin && !o.adminPassword) {
          this._showInitialPassword(oTenant.id + " / " + o.adminUser, oTenant.initialPassword);
        }
      }.bind(this));
    },

    onTenantStatus: function (sAction) {
      api.post("admin/tenants/" + encodeURIComponent(this._selected().id) + "/" + sAction)
        .then(this.onRefresh.bind(this)).catch(this.showError.bind(this));
    },

    // ── Delete ──────────────────────────────────────────────────────────

    onDelete: function (sWhat) {
      var oEntry = this._selected();
      MessageBox.warning(this.getText(sWhat === "tenants" ? "confirmDeleteTenant" : "confirmDeleteEntry", [oEntry.id]), {
        actions: [MessageBox.Action.DELETE, MessageBox.Action.CANCEL],
        emphasizedAction: MessageBox.Action.CANCEL,
        onClose: function (sAction) {
          if (sAction !== MessageBox.Action.DELETE) {
            return;
          }
          api.remove("admin/" + sWhat + "/" + encodeURIComponent(oEntry.id)).then(function () {
            MessageToast.show(this.getText("deleted", [oEntry.id]));
            return this.onRefresh();
          }.bind(this)).catch(this.showError.bind(this));
        }.bind(this)
      });
    }
  });
});
