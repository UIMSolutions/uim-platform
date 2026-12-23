sap.ui.define([
  "uim/analytics/model/models"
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

  /** A content resource (Manage): number fields, list fields and members fixed after the create. */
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
  return {
    connection: content("ConnectionDialog", "Connections", function (f) {
      return ["name", "sourceSystem"].concat(f.connectionType !== "file" ? ["url"] : [])
        .concat(f.authentication === "basic" || f.authentication === "oauth2" ? ["technicalUser"] : []);
    }, [], [], ["connectionType"]),
    asset: content("AssetDialog", "Assets", ["name", "kind"], [], ["dimensions", "measures", "tags"]),
    // a copy of an asset as a new draft (CopyAsset)
    copy: { fragment: "CopyDialog", required: ["name"], result: "showCopied",
      action: function () { return "CopyAsset"; },
      payload: function (f) { return { id: f.id, name: f.name }; } },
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
      numbers(p, ["maxConnections", "maxAssets", "maxUsers"], edit);
      if (edit) {
        delete p.adminUser; // only at onboarding
      }
      return p;
    }, ["adminUser"])
  };
});
