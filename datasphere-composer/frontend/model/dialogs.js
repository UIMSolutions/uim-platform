sap.ui.define([
  "uim/datasphere/composer/model/models"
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
  var DISPLAY = ["edit", "schemaRows"];

  /**
   * A maintained resource: create with a compact payload (POST), change
   * with every editable member (PATCH): empty texts and lists clear
   * optional values, empty secrets keep theirs. immutable: members fixed
   * after the create (not sent on PATCH). json: members that hold a JSON
   * document (checked before saving, formatted in the dialog).
   */
  function resource(fragment, set, required, transform, immutable, json) {
    return {
      fragment: fragment, set: set, required: required, json: json || [],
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

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. result: controller method that shows the
   * result of an action instead of the generic toast.
   */
  return {
    // the catalog (Configure)
    provider: resource("ProviderDialog", "Providers", ["name", "systemType"]),
    product: Object.assign(resource("ProductDialog", "Products", ["providerId", "name"], null, ["providerId"], ["schema"]), {
      /** The JSON list of attributes is edited as a table. */
      fill: function (form) { form.schemaRows = models.schemaRows(form.schema); },
      collect: function (form) { form.schema = models.schemaText(form.schemaRows); }
    }),
    rule: resource("RuleDialog", "Rules", ["name", "model", "identifierAttributes"], function (p) {
      p.identifierAttributes = models.list(p.identifierAttributes);
      p.priority = models.number(p.priority);
      p.matchThreshold = models.number(p.matchThreshold);
      return p;
    }),
    config: resource("ConfigDialog", "Configs", ["dataProductId", "qualityRank"], function (p) {
      p.disabledRuleIds = models.list(p.disabledRuleIds);
      return p;
    }, ["dataProductId"], ["identifierMappings"]),
    mapping: Object.assign(resource("MappingDialog", "Mappings", ["configId", "sourceAttributeName", "targetAttributeName"],
      function (p) {
        p.sortOrder = models.number(p.sortOrder);
        return p;
      }, ["configId"]), {
      /** The delimiter " " is a value of its own: it is always sent (compact would keep it, a trim would not). */
      collect: function (form) { form.delimiter = form.delimiter === undefined || form.delimiter === null ? " " : form.delimiter; }
    }),
    // composition (Compose): the results are shown by the controllers
    ingest: { fragment: "IngestDialog", required: ["dataProductId", "records"], result: "showIngested",
      action: function () { return "IngestRecords"; },
      payload: function (f) { return compact({ dataProductId: f.dataProductId, records: String(f.records).trim(),
        externalIdAttribute: String(f.externalIdAttribute || "").trim() }); } },
    run: { fragment: "RunDialog", required: [], result: "showRun",
      action: function () { return "StartRun"; },
      payload: function (f) { return compact({ name: String(f.name || "").trim(), description: f.description,
        dataProductIds: models.list(f.dataProductIds).join(", ") }); } },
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
      ["maxDataProducts", "maxRunsPerDay", "maxUsers"].forEach(function (name) {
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
