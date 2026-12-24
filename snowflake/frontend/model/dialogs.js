sap.ui.define([
  "uim/snowflake/model/models"
], function (models) {
  "use strict";

  /** Strip empty optional values so the backend applies its defaults. */
  function compact(object) {
    var result = {};
    Object.keys(object).forEach(function (key) {
      var v = object[key];
      if (v !== "" && v !== null && v !== undefined && !(Array.isArray(v) && v.length === 0)) {
        result[key] = v;
      }
    });
    return result;
  }

  function without(object, names) {
    var result = Object.assign({}, object);
    names.forEach(function (n) { delete result[n]; });
    return result;
  }

  /** Secrets are write-only: an empty field keeps the stored value, so it is not sent. */
  var SECRETS = ["password", "adminPassword"];

  /** Read-only members of the forms (shown, never sent). */
  var DISPLAY = ["edit", "accountName"];

  /**
   * A maintained resource: create with a compact payload (POST), change
   * with every editable member (PATCH): empty texts and lists clear
   * optional values, empty secrets keep theirs. immutable: members fixed
   * after the create (not sent on PATCH).
   */
  function resource(fragment, set, required, transform, immutable) {
    return {
      fragment: fragment, set: set, required: required,
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var p = without(f, DISPLAY);
        if (transform) {
          p = transform(p, !!f.edit);
        }
        SECRETS.forEach(function (name) {
          if (p[name] === "") {
            delete p[name];
          }
        });
        return f.edit ? without(p, ["id"].concat(immutable || [])) : compact(p);
      }
    };
  }

  /** An unbound action: the dialog names the row, the result has its new state. */
  function action(fragment, name, required, doneText, payload) {
    return {
      fragment: fragment, required: required, doneText: doneText,
      action: function () { return name; },
      payload: function (f) { return compact(payload(f)); }
    };
  }

  /** A number field: "300" → 300; empty is not sent (the backend default on create, the stored value on edit). */
  function int(p, name) {
    var n = models.number(p[name]);
    if (n === undefined) {
      delete p[name];
    } else {
      p[name] = n;
    }
  }

  /** What lives in an account: the account is fixed after the create. */
  function child(fragment, set, required, transform) {
    return resource(fragment, set, ["accountId"].concat(required), transform, ["accountId"]);
  }

  /** The administrator and region of an account: shared by accounts and requests, where accountName is a real member. */
  var request = resource("RequestDialog", "ProvisioningRequests",
    ["accountName", "region", "adminEmail", "adminFirstName", "adminLastName"]);
  request.payload = function (f) { return compact(without(f, ["edit"])); };

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. doneText: the toast of an action ({0} name,
   * {1} new state).
   */
  return {
    // accounts and what lives in them (Manage)
    account: resource("AccountDialog", "Accounts", ["name", "region"]),
    connector: child("ConnectorDialog", "Connectors", ["name"]),
    warehouse: child("WarehouseDialog", "Warehouses", ["name", "size"], function (p) {
      int(p, "autoSuspend");
      p.autoResume = !!p.autoResume;
      return p;
    }),
    database: child("DatabaseDialog", "Databases", ["name"], function (p) {
      int(p, "retentionDays");
      return p;
    }),
    share: child("ShareDialog", "Shares", ["dataProductId", "shareName"], function (p) {
      int(p, "tableCount");
      return p;
    }),
    snowflakeRole: child("SnowflakeRoleDialog", "SnowflakeRoles", ["name", "privileges"], function (p) {
      p.privileges = models.list(p.privileges);
      p.active = !!p.active;
      return p;
    }),
    // requests (Operate) and their processing (Manage)
    request: request,
    activateAccount: action("ActivateDialog", "ActivateAccount", ["id"], "statusChanged", function (f) {
      return { id: f.id, organizationUrl: f.organizationUrl, activationUrl: f.activationUrl };
    }),
    enroll: action("EnrollDialog", "EnrollConnector", ["id"], "statusChanged", function (f) {
      return { id: f.id, bdcTenantId: f.bdcTenantId };
    }),
    complete: action("CompleteDialog", "CompleteRequest", ["id"], "statusChanged", function (f) {
      return { id: f.id, resultAccountId: f.resultAccountId };
    }),
    fail: action("FailDialog", "FailRequest", ["id", "errorMessage"], "statusChanged", function (f) {
      return { id: f.id, errorMessage: f.errorMessage };
    }),
    // the state of any resource along its state machine (Manage): a PATCH of the set of the row
    state: { fragment: "StateDialog", set: function (f) { return f.set; }, required: ["id", "status"],
      patch: function (f) { return f.id; },
      payload: function (f) { return { status: f.status }; } },
    // identity and access management (Admin)
    role: resource("RoleDialog", "Roles", ["id", "name", "scopes"], function (p) {
      p.scopes = models.list(p.scopes);
      return p;
    }),
    user: { fragment: "UserDialog", set: "Users", required: ["id"],
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var result = { displayName: f.displayName, email: f.email, language: f.language, roles: models.list(f.roles),
          locked: !!f.locked };
        if (f.password) {
          result.password = f.password;
        }
        return f.edit ? result : compact(Object.assign(result, { id: f.id, password: f.password }));
      } },
    // tenants (Admin of the provider tenant): limits empty → the plan's quota
    tenant: resource("TenantDialog", "Tenants", ["id", "name", "plan"], function (p, edit) {
      ["maxAccounts", "maxWarehouses", "maxUsers"].forEach(function (name) {
        var n = models.number(p[name]);
        p[name] = n === undefined ? (edit ? 0 : undefined) : n;
      });
      if (edit) {
        delete p.adminUser; // only at onboarding
      }
      return p;
    }, ["adminUser"])
  };
});
