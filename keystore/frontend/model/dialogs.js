sap.ui.define([
  "uim/keystore/model/models"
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
  var SECRETS = ["password", "content", "value", "adminPassword"];

  /** Read-only members of the forms (shown, never sent). */
  var DISPLAY = ["edit", "hasPassword", "fileName"];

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

  /** The levels decide which owner members are sent: application and subscription only where they apply. */
  function owner(p) {
    if (p.level === "account") {
      p.applicationId = "";
    }
    if (p.level !== "subscription") {
      p.subscriptionId = "";
    }
    return p;
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. result: controller method that shows the
   * result of an action instead of the generic toast.
   */
  return {
    // keystores (Manage): the file is chosen in the dialog (PEM text or base64 of the binary file)
    keystore: resource("KeystoreDialog", "Keystores", ["name", "format", "level"], owner),
    // the keystore of an entry is fixed once created
    entry: resource("EntryDialog", "KeyEntries", ["keystoreId", "alias", "entryType", "format"], function (p) {
      p.keyAlgorithm = p.keyAlgorithm || "";
      return p;
    }, ["keystoreId"]),
    keyPassword: resource("KeyPasswordDialog", "Passwords", ["alias"]),
    // the lookup: what an application receives for a keystore name (subscription → application → account)
    lookup: { fragment: "LookupDialog", required: ["name"], result: "showLookup", keepOpen: true,
      action: function () { return "ResolveKeystore"; },
      payload: function (f) {
        return compact({ name: f.name.trim(), accountId: f.accountId.trim(), applicationId: f.applicationId.trim(),
          subscriptionId: f.subscriptionId.trim() });
      } },
    // a stored password by alias (application first, then the account)
    readPassword: { fragment: "ReadPasswordDialog", required: ["alias"], result: "showRevealed", keepOpen: true,
      action: function () { return "ReadPassword"; },
      payload: function (f) {
        return compact({ alias: f.alias.trim(), accountId: f.accountId.trim(), applicationId: f.applicationId.trim() });
      } },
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
      ["maxKeystores", "maxEntries", "maxPasswords"].forEach(function (name) {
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
