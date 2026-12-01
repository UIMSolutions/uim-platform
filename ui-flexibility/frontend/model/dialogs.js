sap.ui.define([
  "uim/uiflexibility/model/models"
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

  /** Convert form members: multi-line lists, short lists and JSON contents (compact text). */
  function convert(spec) {
    return function (p) {
      (spec.lines || []).forEach(function (n) { p[n] = models.lines(p[n]); });
      (spec.lists || []).forEach(function (n) { p[n] = models.list(p[n]); });
      (spec.json || []).forEach(function (n) {
        var text = models.compactJson(p[n]);
        p[n] = text === null ? p[n] : text; // invalid JSON: the backend explains it
      });
      return p;
    };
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
    application: resource("ApplicationDialog", "Applications", ["id", "name"]),
    change: resource("ChangeDialog", "Changes", ["applicationId", "layer", "changeType", "selector"],
      convert({ lines: ["dependentSelectors"], json: ["content"] }), ["applicationId", "layer", "userId"]),
    variant: resource("VariantDialog", "Variants", ["applicationId", "persistencyKey", "name"],
      convert({ json: ["content"] }), ["applicationId", "persistencyKey", "layer"]),
    personalization: resource("PersonalizationDialog", "Personalizations", ["applicationId", "controlId", "aspect"],
      convert({ json: ["content"] }), ["applicationId", "controlId", "aspect"]),
    version: resource("VersionDialog", "Versions", ["applicationId"], null, ["applicationId"]),
    role: resource("RoleDialog", "Roles", ["id", "name", "scopes"], convert({ lists: ["scopes"] })),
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
