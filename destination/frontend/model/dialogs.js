sap.ui.define([
  "uim/applicationvulnerability/model/models"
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
    // inventory (Configure): the package of a component is fixed once created (a new version is a change)
    application: resource("ApplicationDialog", "Applications", ["name", "environment"], function (p) {
      p.labels = models.list(p.labels);
      return p;
    }),
    component: resource("ComponentDialog", "Components", ["applicationId", "ecosystem", "name", "version"], null,
      ["applicationId", "ecosystem", "name"]),
    // vulnerability database (Configure): the id is the CVE / GHSA id
    advisory: resource("AdvisoryDialog", "Advisories", ["id", "title", "packageName", "affectedVersions"],
      function (p, edit) {
        p.cvssScore = models.number(p.cvssScore);
        p.references = models.list(p.references);
        p.publishedAt = models.endOfDay(p.publishedAt);
        if (edit) {
          p.cvssScore = p.cvssScore === undefined ? 0 : p.cvssScore;
          p.publishedAt = p.publishedAt || null;
        }
        return p;
      }),
    // a software bill of materials into an application (Scan), scanned right away
    "import": { fragment: "ImportDialog", required: ["applicationId", "components"], result: "showImported",
      action: function () { return "ImportComponents"; },
      payload: function (f) {
        return { applicationId: f.applicationId, ecosystem: f.ecosystem, components: models.componentLines(f.components),
          replace: !!f.replace, scan: !!f.scan };
      } },
    // remediation (Remediate): assignee, due date and note of a finding; its status via SetFindingStatus
    finding: { fragment: "FindingDialog", set: "Findings", required: ["id"],
      patch: function (f) { return f.id; },
      payload: function (f) {
        return { assignee: f.assignee, note: f.note, dueAt: models.endOfDay(f.dueAt) || null };
      } },
    status: { fragment: "StatusDialog", required: ["id", "status"], doneText: "statusChanged",
      action: function () { return "SetFindingStatus"; },
      payload: function (f) { return { id: f.id, status: f.status, note: f.note }; } },
    // a risk acceptance (Remediate) for a finding until a date; decided by someone else (Configure)
    exception: Object.assign(resource("ExceptionDialog", "Exceptions", ["findingId", "justification", "expiresAt"],
      function (p) {
        p.expiresAt = models.endOfDay(p.expiresAt);
        delete p.number;
        return p;
      }, ["findingId"]), { createdText: "exceptionRequested" }),
    decision: { fragment: "DecisionDialog", required: ["id", "decision"], doneText: "statusChanged",
      action: function () { return "DecideException"; },
      payload: function (f) { return { id: f.id, decision: f.decision, note: f.note }; } },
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
