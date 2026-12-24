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
  var DISPLAY = ["edit", "situationTemplateName"];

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

  /** An unbound action of situation processing: the dialog shows the situation, the result its new state. */
  function action(fragment, name, required, doneText, payload) {
    return {
      fragment: fragment, required: required, doneText: doneText,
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

  /** The context data of a situation and the parameters of an action are JSON objects in a text. */
  function trimmed(p, name) {
    if (typeof p[name] === "string") {
      p[name] = p[name].trim();
    }
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. doneText: the toast of an action ({0} name,
   * {1} new state).
   */
  return {
    // automation: the template of a situation or rule is fixed after the create
    template: resource("TemplateDialog", "SituationTemplates", ["name", "category"], function (p) {
      p.labels = models.list(p.labels);
      int(p, "resolutionHours");
      return p;
    }),
    situation: resource("SituationDialog", "Situations", ["situationTemplateId", "name"], function (p) {
      trimmed(p, "contextData");
      return p;
    }, ["situationTemplateId"]),
    action: resource("ActionDialog", "SituationActions", ["name", "actionType"], function (p) {
      trimmed(p, "parameters");
      p.requiresConfirmation = !!p.requiresConfirmation;
      return p;
    }),
    rule: resource("RuleDialog", "AutomationRules", ["situationTemplateId", "actionId", "name", "conditionOperator"],
      function (p) {
        int(p, "priority");
        p.autoResolve = !!p.autoResolve;
        if (!models.needsValue(p.conditionOperator)) {
          p.conditionValue = "";
        }
        if (p.conditionOperator === "always") {
          p.conditionField = "";
        }
        return p;
      }, ["situationTemplateId"]),
    // processing of situations (Process)
    assign: action("AssignDialog", "AssignSituation", ["id"], "situationAssigned", function (f) {
      return { id: f.id, user: String(f.user || "").trim() };
    }),
    resolve: action("ResolveDialog", "ResolveSituation", ["id"], "situationResolved", function (f) {
      return { id: f.id, actionId: f.actionId, message: f.message };
    }),
    escalate: action("EscalateDialog", "EscalateSituation", ["id"], "situationEscalated", function (f) {
      return { id: f.id, message: f.message };
    }),
    dismiss: action("DismissDialog", "DismissSituation", ["id"], "situationDismissed", function (f) {
      return { id: f.id, message: f.message };
    }),
    situationStatus: action("SituationStatusDialog", "SetSituationStatus", ["id", "status"], "statusChanged", function (f) {
      return { id: f.id, status: f.status, message: f.message };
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
