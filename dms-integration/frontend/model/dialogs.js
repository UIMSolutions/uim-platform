sap.ui.define([
  "uim/dms/model/models"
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

  /** Number fields: empty ones are left to the backend (create) or become 0 (change). */
  function numbers(p, names, edit) {
    names.forEach(function (name) {
      var n = models.number(p[name]);
      p[name] = n === undefined && edit ? 0 : n;
    });
    return p;
  }

  /** A content resource (Write): number fields, list fields and members fixed after the create. */
  function content(fragment, set, required, numberFields, listFields, immutable, references) {
    var def = resource(fragment, set, required, function (p, edit) {
      numbers(p, numberFields, edit);
      listFields.forEach(function (name) { p[name] = models.list(p[name]); });
      return p;
    }, immutable);
    def.references = references || [];
    return def;
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields (a list or a function of the form) and payload builder. result: controller
   * method that shows the result of an action instead of the generic toast.
   */
  /** "" → "", "5" → 5 MB in bytes. */
  function megabytes(text, edit) {
    var n = models.number(text);
    if (n === undefined) {
      return edit ? 0 : undefined;
    }
    return typeof n === "number" ? Math.round(n * 1048576) : n;
  }

  return {
    repository: resource("RepositoryDialog", "Repositories", function (f) {
      return ["name"].concat(f.repositoryType !== "managed" ? ["externalUrl", "technicalUser"] : []);
    }, function (p, edit) {
      p.capacityLimitBytes = megabytes(p.capacityMb, edit);
      delete p.capacityMb;
      p.allowedMimeTypes = models.list(p.allowedMimeTypes);
      if (p.repositoryType === "managed") {
        p.cmisVersion = "none";
      } else if (p.cmisVersion === "none") {
        p.cmisVersion = "1.1";
      }
      return p;
    }, ["repositoryType"]),
    folder: resource("FolderDialog", "Folders", ["name", "repositoryId"], null, ["repositoryId"]),
    document: content("DocumentDialog", "Documents", ["name"], [], ["tags"], ["repositoryId"]),
    // an access control entry on a repository, folder or document; the target is fixed after the create
    permission: resource("PermissionDialog", "Permissions", function (f) {
      return ["repositoryId"].concat(f.target === "folder" ? ["folderId"] : f.target === "document" ? ["documentId"] : [])
        .concat(f.principalType !== "everyone" ? ["principalId"] : []);
    }, function (p) {
      if (p.target !== "folder") {
        p.folderId = "";
      }
      if (p.target !== "document") {
        p.documentId = "";
      }
      if (p.principalType === "everyone") {
        p.principalId = "";
      }
      delete p.target;
      return p;
    }, ["repositoryId", "folderId", "documentId"]),
    // check-in of a checked-out document: a new minor or major version (CheckInDocument)
    checkin: { fragment: "CheckInDialog", required: [], result: "showCheckedIn",
      action: function () { return "CheckInDocument"; },
      payload: function (f) { return { id: f.id, major: !!f.major, comment: f.comment }; } },
    // new content of a document (PUT /documents/{id}/content): handled by the controller
    upload: { fragment: "UploadDialog", required: ["fileName"], custom: "uploadContent" },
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
      numbers(p, ["maxRepositories", "maxDocuments", "maxUsers"], edit);
      if (edit) {
        delete p.adminUser; // only at onboarding
      }
      return p;
    }, ["adminUser"])
  };
});
