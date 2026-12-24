sap.ui.define([
  "uim/htmlrepository/model/models"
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
  var DISPLAY = ["edit", "appName"];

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

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. doneText: the toast of an action ({0} name,
   * {1} new state).
   */
  return {
    // repository: the plan of a host, the host of an application and the application of a version are fixed
    host: resource("HostDialog", "AppHosts", ["name", "plan"], function (p, edit) {
      p.labels = models.list(p.labels);
      var n = models.number(p.sizeLimitMb);
      p.sizeLimitMb = n === undefined ? (edit ? 0 : undefined) : n;
      return p;
    }, ["plan"]),
    app: resource("AppDialog", "Apps", ["appHostId", "name"], function (p) {
      p.labels = models.list(p.labels);
      return p;
    }, ["appHostId", "name"]),
    version: resource("VersionDialog", "AppVersions", ["appId", "versionCode", "entryPoint"], null, ["appId", "versionCode"]),
    route: resource("RouteDialog", "AppRoutes", ["name", "source", "appId"], function (p, edit) {
      var n = models.number(p.priority);
      p.priority = n === undefined ? (edit ? 0 : undefined) : n;
      p.csrfProtection = !!p.csrfProtection;
      p.enabled = !!p.enabled;
      return p;
    }),
    // actions
    deploy: action("DeployDialog", "DeployApp", ["id", "versionId"], "appDeployed", function (f) {
      return { id: f.id, versionId: f.versionId, message: f.message };
    }),
    undeploy: action("UndeployDialog", "UndeployApp", ["id"], "appUndeployed", function (f) {
      return { id: f.id, message: f.message };
    }),
    copyVersion: action("CopyVersionDialog", "CopyVersion", ["id", "versionCode"], "versionCopied", function (f) {
      return { id: f.id, versionCode: String(f.versionCode || "").trim() };
    }),
    suspend: action("SuspendDialog", "SuspendHost", ["id"], "hostSuspended", function (f) {
      return { id: f.id, reason: f.reason };
    }),
    // a file or a ZIP archive into a draft version (REST multipart, see AppDetail.onUpload)
    upload: { fragment: "UploadDialog", required: ["versionId"], result: "afterUpload", keepOpen: true,
      payload: function (f) { return f; } },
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
      ["maxAppHosts", "maxApps", "maxUsers"].forEach(function (name) {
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
