sap.ui.define([
  "uim/responsibility/model/models"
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

  function numbers(p, names) {
    names.forEach(function (n) { p[n] = Number(p[n]) || 0; });
    return p;
  }

  function lists(p, names) {
    names.forEach(function (n) { p[n] = models.list(p[n]); });
    return p;
  }

  /**
   * A maintained resource: create with a compact payload (POST), change
   * with every editable member (PATCH) — empty texts clear optional values.
   * immutable: members that are sent on create only.
   */
  function resource(fragment, set, required, transform, immutable) {
    return {
      fragment: fragment, set: set, required: required,
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var p = without(f, ["edit"]);
        if (transform) {
          p = transform(p);
        }
        if (!f.edit) {
          return compact(p);
        }
        return without(p, ["id"].concat(immutable || []));
      }
    };
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key), required form fields and payload builder.
   */
  return {
    // organization (Maintain)
    category: resource("CategoryDialog", "Categories", ["name"]),
    teamType: resource("TeamTypeDialog", "TeamTypes", ["name", "categoryId"]),
    team: resource("TeamDialog", "Teams", ["name", "teamTypeId"], null, ["status"]),
    member: resource("MemberDialog", "Members", ["teamId", "userId"], null, ["teamId"]),
    "function": resource("FunctionDialog", "Functions", ["name"]),
    // responsibilities (Configure)
    context: resource("ContextDialog", "Contexts", ["name", "objectType"]),
    rule: resource("RuleDialog", "Rules", ["contextId", "name", "ruleType"], function (p) {
      return numbers(lists(p, ["agents", "functionIds", "roles"]), ["priority", "maxLevels"]);
    }, ["contextId"]),
    definition: resource("DefinitionDialog", "Definitions", ["contextId", "name"], function (p) {
      return numbers(lists(p, ["functionIds"]), ["priority"]);
    }, ["contextId"]),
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
      } }
  };
});
