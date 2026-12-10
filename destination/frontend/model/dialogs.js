sap.ui.define([
  "uim/destination/model/models"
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
  var SECRETS = ["password", "clientSecret", "tokenServicePassword", "adminPassword"];

  /** Read-only members of the forms (shown, never sent). */
  var DISPLAY = ["edit", "hasPassword", "hasClientSecret", "hasTokenServicePassword"];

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

  /** Fragment ids as a list, properties one "name=value" per line. */
  function references(p) {
    if (p.fragments !== undefined) {
      p.fragments = models.list(p.fragments);
    }
    p.properties = models.lines(p.properties);
    return p;
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. result: controller method that shows the
   * result of an action instead of the generic toast.
   */
  return {
    // configuration (Manage)
    destination: resource("DestinationDialog", "Destinations", ["name", "destinationType", "authentication"],
      references),
    fragment: resource("FragmentDialog", "Fragments", ["name"], references),
    // the kind of a certificate is fixed once created (a keystore does not become a truststore)
    certificate: resource("CertificateDialog", "Certificates", ["name", "kind", "format"], function (p, edit) {
      p.format = p.format || "pem";
      if (edit && !p.content) {
        delete p.content; // keep the stored certificate
      }
      return p;
    }, ["kind"]),
    // SAP BTP export format (JSON array of destinations)
    "import": { fragment: "ImportDialog", required: ["content"], result: "showImported",
      action: function () { return "ImportDestinations"; },
      payload: function (f) { return { content: f.content, overwrite: !!f.overwrite }; } },
    // the find API: what an application receives for a destination name
    lookup: { fragment: "LookupDialog", required: ["name"], result: "showLookup", keepOpen: true,
      action: function () { return "FindDestination"; },
      payload: function (f) {
        return compact({ name: f.name.trim(), serviceInstance: f.serviceInstance.trim(), fragment: f.fragment.trim(),
          userToken: f.userToken.trim() });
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
      ["maxDestinations", "maxCertificates", "maxFragments"].forEach(function (name) {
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
