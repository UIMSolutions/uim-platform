sap.ui.define([
  "uim/alertnotification/model/models"
], function (models) {
  "use strict";

  /** Strip empty optional values so the backend applies its defaults (plan limits, policies …). */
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

  /** Number inputs → numbers; an empty input is left out on create and is 0 on PATCH. */
  function numbers(names, then) {
    return function (p, edit) {
      names.forEach(function (n) {
        var v = models.number(p[n]);
        p[n] = v === undefined ? (edit ? 0 : undefined) : v;
      });
      return then ? then(p, edit) : p;
    };
  }

  /**
   * A maintained resource: create with a compact payload (POST), change
   * with every editable member (PATCH) — empty texts clear optional values.
   * immutable: members that are sent on create only (the instance of a
   * binding, rule or key, the region of an instance, the plan status).
   */
  function resource(fragment, set, required, transform, immutable) {
    return {
      fragment: fragment, set: set, required: required,
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var p = without(f, ["edit"]);
        if (transform) {
          p = transform(p, !!f.edit);
        }
        if (!f.edit) {
          return compact(p);
        }
        return without(p, ["id"].concat(immutable || []));
      }
    };
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. result: controller method that shows the
   * result of an action instead of the generic toast.
   */
  return {
    // catalog (Configure)
    plan: resource("PlanDialog", "ServicePlans", ["name", "code", "tier"],
      numbers(["memoryMb", "maxConnections", "maxBindings", "backupRetentionDays"], function (p) {
        p.hyperscalers = models.list(p.hyperscalers);
        return p;
      }), ["status"]),
    // provisioning (Provision)
    instance: resource("InstanceDialog", "ServiceInstances", ["name", "planId", "region"],
      numbers(["memoryMb", "maxConnections", "timeoutSeconds", "backupIntervalHours", "backupRetentionDays"]),
      ["name", "hyperscaler", "region"]),
    accessRule: resource("AccessRuleDialog", "AccessRules", ["instanceId", "cidr"], numbers(["priority"]),
      ["instanceId"]),
    // connectivity and data (Operate)
    binding: resource("BindingDialog", "ServiceBindings", ["instanceId", "name"], null, ["instanceId", "name"]),
    backup: resource("BackupDialog", "Backups", ["instanceId"], null, ["instanceId"]),
    cacheEntry: resource("CacheEntryDialog", "CacheEntries", ["instanceId", "key", "value"], numbers(["ttlSeconds"]),
      ["instanceId", "key"]),
    // status changes (plans Configure; instances Operate, deleting Provision; backups Operate)
    status: { fragment: "StatusDialog", required: ["id", "status"], doneText: "statusChanged",
      action: function (f) { return f.action; },
      payload: function (f) {
        var p = { id: f.id, status: f.status };
        if (models.WITH_MESSAGE.indexOf(f.action) >= 0 && f.message) {
          p.message = f.message;
        }
        return p;
      } },
    // would a client from the address reach the instance? (Read)
    checkAccess: { fragment: "CheckAccessDialog", required: ["instanceId", "address"], result: "showAccessDecision",
      keepOpen: true,
      action: function () { return "CheckAccess"; },
      payload: function (f) { return { instanceId: f.instanceId, address: String(f.address).trim() }; } },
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
      } }
  };
});
