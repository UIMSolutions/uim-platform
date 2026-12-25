sap.ui.define([
  "uim/postgres/model/models"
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
  var DISPLAY = ["edit", "instanceName"];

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

  /** Number fields of a form. */
  function ints(names) {
    return function (p) {
      names.forEach(function (name) { int(p, name); });
      return p;
    };
  }

  /** What belongs to an instance: the instance is fixed after the create (immutable: further fixed members). */
  function child(fragment, set, required, transform, immutable) {
    return resource(fragment, set, ["instanceId"].concat(required), transform, ["instanceId"].concat(immutable || []));
  }

  /**
   * The expiry of a binding: the date picker holds a day, the binding ends
   * with it (UTC). An unchanged day keeps the stored time; no day: never.
   */
  function expiry(p, edit) {
    var day = p.expiry;
    var stored = p.expiresAt;
    delete p.expiry;
    delete p.expiresAt;
    if (day) {
      if (day !== String(stored || "").substring(0, 10)) {
        p.expiresAt = day + "T23:59:59Z";
      }
    } else if (edit) {
      p.expiresAt = null;
    }
    return p;
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. doneText: the toast of an action ({0} name,
   * {1} new state).
   */
  return {
    // plans, instances and what belongs to them (Manage)
    plan: resource("PlanDialog", "Plans", ["name", "tier"], ints(["memoryGb", "storageGb", "maxConnections"])),
    instance: resource("InstanceDialog", "Instances", ["name", "planId", "region"], ints(["memoryGb", "storageGb", "port"]),
      ["hyperscaler", "region"]),
    binding: child("BindingDialog", "Bindings", ["name", "appId"], expiry, ["appId"]),
    databaseUser: child("DatabaseUserDialog", "DatabaseUsers", ["username", "roles"], function (p) {
      p.roles = models.list(p.roles);
      return p;
    }),
    extension: child("ExtensionDialog", "Extensions", ["extensionName"], null, ["extensionName"]),
    backupPolicy: child("BackupPolicyDialog", "BackupPolicies", [], ints(["retentionPeriod"])),
    maintenanceWindow: child("MaintenanceWindowDialog", "MaintenanceWindows", ["dayOfWeek"],
      ints(["startHourUtc", "durationHours"])),
    configuration: child("ConfigurationDialog", "Configurations", [], function (p) {
      p.auditLogLevels = models.list(p.auditLogLevels);
      return ints(["maxConnections", "workMem", "sharedBuffersMb"])(p);
    }),
    // operations with parameters
    activateInstance: action("ActivateDialog", "ActivateInstance", ["id", "host"], "statusChanged", function (f) {
      return { id: f.id, host: f.host };
    }),
    runBackup: action("RunBackupDialog", "RunBackup", ["id"], "statusChanged", function (f) {
      return { id: f.id, errorMessage: f.errorMessage };
    }),
    connection: { fragment: "ConnectionDialog" }, // display only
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
      ["maxInstances", "maxBindings", "maxUsers"].forEach(function (name) {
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
