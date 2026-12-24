sap.ui.define([
  "uim/solutionlifecycle/model/models"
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
  var DISPLAY = ["edit"];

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

  /** An unbound action that starts an operation; the page follows it (BaseController.onOperationStarted). */
  function start(fragment, name, required, payload) {
    return {
      fragment: fragment, required: required, result: "onOperationStarted",
      action: function () { return name; },
      payload: function (f) { return compact(payload(f)); }
    };
  }

  /** A number field: "24" → 24; empty is not sent (the backend default on create, the stored value on edit). */
  function int(p, name) {
    var n = models.number(p[name]);
    if (n === undefined) {
      delete p[name];
    } else {
      p[name] = n;
    }
  }

  /** JSON texts (descriptors) are sent without surrounding white space. */
  function trimmed(text) {
    return String(text || "").trim();
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. result: the method that takes the result of
   * an action.
   */
  return {
    // the facts of an archive; its content is fixed after the upload
    archive: resource("ArchiveDialog", "MtaArchives", [], function (p) {
      p.targetPlatforms = models.list(p.targetPlatforms);
      p.descriptor = trimmed(p.descriptor);
      int(p, "fileSizeBytes");
      return p;
    }, ["mtaId", "mtaVersion", "namespace", "fileSizeBytes", "checksum", "descriptor"]),
    // lifecycle (Deploy): each starts an operation
    deploy: start("DeployDialog", "DeployMta", ["archiveId"], function (f) {
      return { archiveId: f.archiveId, solutionType: f.solutionType, spaceId: trimmed(f.spaceId),
        extensionDescriptor: trimmed(f.extensionDescriptor) };
    }),
    update: start("UpdateDialog", "UpdateMta", ["id", "archiveId"], function (f) {
      return { id: f.id, archiveId: f.archiveId, extensionDescriptor: trimmed(f.extensionDescriptor) };
    }),
    subscribe: start("SubscribeDialog", "SubscribeMta", ["providerTenantId", "providerMtaId"], function (f) {
      return { providerTenantId: f.providerTenantId, providerMtaId: f.providerMtaId, providerSpaceId: f.providerSpaceId,
        extensionDescriptor: trimmed(f.extensionDescriptor) };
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
      ["maxSolutions", "maxSubscriptions", "maxUsers"].forEach(function (name) {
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
