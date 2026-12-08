sap.ui.define([
  "uim/featureflags/model/models"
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

  /**
   * A maintained resource: create with a compact payload (POST), change
   * with every editable member (PATCH): empty texts and lists clear
   * optional values. immutable: members fixed after the create (not sent
   * on PATCH); omit: members of the form only.
   */
  function resource(fragment, set, required, transform, immutable, omit) {
    return {
      fragment: fragment, set: set, required: required,
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var p = without(f, ["edit"].concat(omit || []));
        if (transform) {
          p = transform(p, !!f.edit);
        }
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
    // configuration (Configure)
    instance: resource("InstanceDialog", "Instances", ["name", "environment"], function (p) {
      p.labels = models.list(p.labels);
      return p;
    }),
    // the state changes via SetFlagState (Toggle); instance, name and type are fixed once created
    flag: resource("FlagDialog", "Flags", ["instanceId", "name", "type"], function (p, edit) {
      p.variations = models.lines(p.variations);
      p.labels = models.list(p.labels);
      p.expiresAt = models.endOfDay(p.expiresAt);
      if (edit) {
        delete p.state;
        p.expiresAt = p.expiresAt || null; // clears the expiry
      }
      return p;
    }, ["instanceId", "name", "type"], ["variationList"]),
    // only the members of the rule type are sent; the flag is fixed once created
    rule: resource("RuleDialog", "Rules", ["flagId", "name", "ruleType", "variation"], function (p) {
      p.priority = models.number(p.priority);
      p.identifiers = p.ruleType === "identifiers" ? models.list(p.identifiers) : [];
      p.percentage = p.ruleType === "percentage" ? models.number(p.percentage) : 0;
      if (p.ruleType !== "attribute") {
        p.attribute = "";
        p.values = [];
        p.operator = "equals";
      } else {
        p.values = models.list(p.values);
      }
      return p;
    }, ["flagId"], ["flagType", "variationList"]),
    // copy a flag with its rules to an instance (Configure); the copy starts disabled
    copy: { fragment: "CopyDialog", required: ["id", "instanceId"], result: "showCopied",
      action: function () { return "CopyFlag"; },
      payload: function (f) { return { id: f.id, instanceId: f.instanceId }; } },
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
