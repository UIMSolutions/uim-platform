sap.ui.define([
  "uim/servicemanager/model/models"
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
  var SECRETS = ["password", "adminPassword", "credentials"];

  /** Read-only members of the forms (shown, never sent). */
  var DISPLAY = ["edit", "offeringId", "number", "hasCredentials"];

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

  /** An unbound action: the dialog shows the object, the result its new state. */
  function action(fragment, name, required, doneText, payload) {
    return {
      fragment: fragment, required: required, doneText: doneText,
      action: function () { return name; },
      payload: function (f) { return compact(payload(f)); }
    };
  }

  /** Only an administrator sets these states; "registrationFailed" is set by the catalog sync. */
  function settableStatus(p, edit) {
    if (!edit || p.status === "registrationFailed") {
      delete p.status;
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
    // services (Write): platform and offering of an instance are fixed
    instance: resource("InstanceDialog", "ServiceInstances", ["name", "planId"], function (p, edit) {
      if (!edit) {
        delete p.usable;
      }
      return p;
    }, ["platformId"]),
    binding: resource("BindingDialog", "ServiceBindings", ["name", "instanceId"]),
    label: resource("LabelDialog", "Labels", ["resourceId", "key"], null, ["resourceType", "resourceId", "key"]),
    // registry (Admin)
    broker: resource("BrokerDialog", "ServiceBrokers", ["name", "brokerUrl"], settableStatus),
    platform: resource("PlatformDialog", "Platforms", ["name"], settableStatus),
    failOperation: action("FailOperationDialog", "CompleteOperation", ["id"], "operationCompleted", function (f) {
      return { operationId: f.id, succeeded: false, errorMessage: f.errorMessage };
    }),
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
