sap.ui.define([
  "uim/customeridentity/model/models"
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
  var DISPLAY = ["edit", "number", "parameters"];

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

  /** An unbound OData action of a dialog. */
  function action(fragment, name, required, payload, extra) {
    return Object.assign({ fragment: fragment, required: required, action: function () { return name; },
      payload: payload }, extra || {});
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. result: controller method that shows the
   * result of an action (or of a create: createdResult) instead of the
   * generic toast.
   */
  return {
    // ── content (Design) ────────────────────────────────────────────────
    catalog: resource("CatalogDialog", "Catalogs", ["name"], function (p) {
      p.labels = models.list(p.labels);
      return p;
    }),
    // definitions are JSON texts: the backend validates them (steps, expressions, inputs)
    command: resource("CommandDialog", "Commands", ["catalogId", "name", "steps"], function (p) {
      p.labels = models.list(p.labels);
      var timeout = models.number(p.timeoutSeconds);
      p.timeoutSeconds = timeout === undefined ? 600 : timeout;
      p.deprecated = !!p.deprecated;
      return p;
    }, ["catalogId"]),
    inputSet: resource("InputSetDialog", "InputSets", ["name", "commandId"], function (p) {
      p.values = models.lines(p.values);
      p.sensitiveKeys = models.list(p.sensitiveKeys);
      return p;
    }, ["commandId"]),
    copy: action("CopyDialog", "CopyCommand", ["id"], function (f) {
      return compact({ id: f.id, newId: f.newId.trim(), catalogId: f.catalogId });
    }, { result: "showCopied" }),
    // the content format of ExportCatalog (catalog with its commands)
    "import": action("ImportDialog", "ImportCatalog", ["content"], function (f) {
      return { content: f.content };
    }, { result: "showImported" }),

    // ── operation (Execute) ─────────────────────────────────────────────
    execute: action("ExecuteDialog", "ExecuteCommand", ["commandId"], function (f) {
      return compact({ commandId: f.commandId, inputSetId: f.inputSetId, input: models.lines(f.input).join("\n"),
        note: f.note.trim() });
    }, { result: "showStarted" }),
    decision: action("DecisionDialog", "DecideExecution", ["id", "decision"], function (f) {
      return compact({ id: f.id, decision: f.decision, note: f.note.trim() });
    }, { doneText: "decided" }),
    cancel: action("CancelDialog", "CancelExecution", ["id"], function (f) {
      return compact({ id: f.id, note: f.note.trim() });
    }, { doneText: "cancelled" }),
    event: action("EventDialog", "PublishEvent", ["eventType"], function (f) {
      return compact({ eventType: f.eventType.trim(), source: f.source.trim(), data: f.data.trim() });
    }, { result: "showPublished" }),
    schedule: resource("ScheduleDialog", "Schedules", ["name", "commandId", "kind"], function (p) {
      p.input = models.lines(p.input);
      if (p.kind === "once") {
        p.cron = "";
      } else {
        p.runAt = "";
      }
      return p;
    }, ["commandId"]),
    trigger: resource("TriggerDialog", "Triggers", ["name", "eventType", "commandId"], function (p) {
      p.inputMapping = models.lines(p.inputMapping);
      p.active = !!p.active;
      return p;
    }, ["commandId"]),

    // ── service accounts (Configure): the secret is shown once ──────────
    account: Object.assign(resource("AccountDialog", "ServiceAccounts", ["name", "scopes"], function (p) {
      p.scopes = models.list(p.scopes);
      return p;
    }), { createdResult: "showSecret" }),

    // ── identity and access management (Admin) ──────────────────────────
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
      ["maxCommands", "maxExecutionsPerDay", "maxSchedules"].forEach(function (name) {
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
