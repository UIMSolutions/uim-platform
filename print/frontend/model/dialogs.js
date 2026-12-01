sap.ui.define([
  "uim/print/model/models"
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
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder.
   */
  return {
    queue: resource("QueueDialog", "Queues", ["id", "name"], function (p) {
      p.maxRetries = Number(p.maxRetries);
      p.retentionDays = Number(p.retentionDays);
      return p;
    }),
    printer: resource("PrinterDialog", "Printers", ["id", "name"], function (p) {
      p.port = Number(p.port) || 0;
      p.supportedFormats = models.list(p.supportedFormats);
      p.supportedPaperFormats = models.list(p.supportedPaperFormats);
      return p;
    }),
    client: resource("ClientDialog", "Clients", ["id", "name"]),
    document: resource("DocumentDialog", "Documents", ["fileName"], function (p) {
      delete p.sizeBytes;
      return p;
    }, ["fileName", "mimeType", "format", "content", "storageUri"]),
    task: resource("TaskDialog", "Tasks", ["documentId"], function (p) {
      p.copies = Number(p.copies);
      p.priority = Number(p.priority);
      return p;
    }, ["queueId", "documentId"]),
    /** Upload a file and submit a task in one step. */
    print: { fragment: "PrintDialog", action: "SubmitPrintJob", doneText: "printSubmitted", required: ["fileName", "content"],
      payload: function (f) {
        var p = compact(without(f, ["edit", "sizeBytes"]));
        p.copies = Number(f.copies);
        p.priority = Number(f.priority);
        p.colorPrint = !!f.colorPrint;
        p.duplexPrint = !!f.duplexPrint;
        p.senderApplication = p.senderApplication || "Print Service UI";
        return p;
      } },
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
