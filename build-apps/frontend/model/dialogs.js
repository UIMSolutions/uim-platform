sap.ui.define([
  "uim/buildapps/model/models"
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
  var DISPLAY = ["edit", "fieldRows", "hasCredentials"];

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
    // applications and their content (Design; the backend also checks the role in the project)
    application: resource("ApplicationDialog", "Applications", ["name", "appType"], function (p) {
      p.supportedLanguages = models.list(p.supportedLanguages);
      return p;
    }, [], ["themeConfig", "globalVariables"]),
    page: resource("PageDialog", "Pages", ["applicationId", "name"], function (p) {
      p.sortOrder = models.number(p.sortOrder);
      return p;
    }, ["applicationId"], ["componentTree", "layoutConfig", "styleOverrides", "pageVariables"]),
    component: resource("ComponentDialog", "Components", ["name"], null, [],
      ["properties", "styleProperties", "eventBindings", "dataBindings", "childComponents"]),
    entity: Object.assign(resource("EntityDialog", "DataEntities", ["applicationId", "name"], null, ["applicationId"],
      ["relations", "validationRules", "defaultValues", "indexes"]), {
      /** The JSON list of fields is edited as a table. */
      fill: function (form) { form.fieldRows = models.jsonList(form.fields); },
      collect: function (form) { form.fields = models.fieldsText(form.fieldRows); }
    }),
    connection: resource("ConnectionDialog", "Connections", ["applicationId", "name"], null, ["applicationId"],
      ["headers", "queryParams", "responseMapping"]),
    flow: resource("FlowDialog", "Flows", ["applicationId", "name"], null, ["applicationId"],
      ["nodes", "connections", "triggerConfig", "variables", "errorHandler"]),
    member: resource("MemberDialog", "Members", ["applicationId", "userId"], function (p) {
      p.permissions = models.list(p.permissions);
      return p;
    }, ["applicationId", "userId"]),
    // builds (Build): the result opens on the build page
    build: { fragment: "BuildDialog", required: ["applicationId", "buildTarget"], json: ["buildConfig"], result: "showBuild",
      action: function () { return "StartBuild"; },
      payload: function (f) { return compact(without(f, ["appType"])); } },
    deploy: { fragment: "DeployDialog", required: ["id"], result: "showDeployed",
      action: function () { return "DeployBuild"; },
      payload: function (f) { return compact({ id: f.id, deployUrl: String(f.deployUrl || "").trim() }); } },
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
      ["maxApplications", "maxBuildsPerDay", "maxUsers"].forEach(function (name) {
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
