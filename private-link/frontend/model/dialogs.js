sap.ui.define([
  "uim/privatelink/model/models"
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
  var DISPLAY = ["edit", "serviceInstanceName", "iaasProviderText"];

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

  /** An unbound action of the approval workflow: the dialog shows the object, the result its new state. */
  function action(fragment, name, required, doneText, payload) {
    return {
      fragment: fragment, required: required, doneText: doneText,
      action: function () { return name; },
      payload: function (f) { return compact(payload(f)); }
    };
  }

  /** "443" → 443; empty → undefined (left to the backend). */
  function port(value) {
    return models.number(value);
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. doneText: the toast of an action ({0} name,
   * {1} new state).
   */
  return {
    // connectivity: provider and resource of an instance, the instance of an endpoint or binding are fixed
    instance: resource("InstanceDialog", "ServiceInstances", ["name", "iaasProvider", "resourceId", "region"], function (p) {
      p.labels = models.list(p.labels);
      return p;
    }, ["iaasProvider", "resourceId"]),
    endpoint: resource("EndpointDialog", "PrivateEndpoints", ["serviceInstanceId", "name"], function (p, edit) {
      var n = port(p.port);
      p.port = n === undefined ? (edit ? 0 : undefined) : n;
      return p;
    }, ["serviceInstanceId"]),
    binding: resource("BindingDialog", "ServiceBindings", ["serviceInstanceId", "applicationId"], null,
      ["serviceInstanceId", "applicationId"]),
    // the approval workflow of private endpoints (Manage)
    approve: action("ApproveDialog", "ApproveEndpoint", ["id", "privateIpAddress", "hostname", "port"], "endpointApproved", function (f) {
      return { id: f.id, privateIpAddress: String(f.privateIpAddress || "").trim(), hostname: String(f.hostname || "").trim(),
        port: port(f.port), providerEndpointId: String(f.providerEndpointId || "").trim(), message: f.message };
    }),
    reject: action("RejectDialog", "RejectEndpoint", ["id"], "endpointRejected", function (f) {
      return { id: f.id, message: f.message };
    }),
    endpointStatus: action("EndpointStatusDialog", "SetEndpointStatus", ["id", "status"], "statusChanged", function (f) {
      return { id: f.id, status: f.status, message: f.message };
    }),
    suspend: action("SuspendDialog", "SuspendInstance", ["id"], "instanceSuspended", function (f) {
      return { id: f.id, reason: f.reason };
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
