sap.ui.define([
  "uim/integrationsuite/model/models"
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
  var DISPLAY = ["edit", "number"];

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
  /** Number members of a form: "" → the backend's default (create) or 0 (change). */
  function numbers(p, names, edit) {
    names.forEach(function (name) {
      var n = models.number(p[name]);
      p[name] = n === undefined ? (edit ? 0 : undefined) : n;
    });
    return p;
  }

  function lists(p, names) {
    names.forEach(function (name) { p[name] = models.list(p[name]); });
    return p;
  }

  return {
    // ── design time (Develop): packages, flows, mappings ────────────────
    "package": resource("PackageDialog", "IntegrationPackages", ["name"], function (p) {
      return lists(p, ["tags"]);
    }),
    // the package of a flow or a mapping is fixed after the create
    flow: resource("FlowDialog", "IntegrationFlows", ["packageId", "name"], function (p, edit) {
      p.steps = models.lines(p.steps);
      return numbers(p, ["timeoutSeconds"], edit);
    }, ["packageId"]),
    mapping: resource("MappingDialog", "MessageMappings", ["packageId", "name"], null, ["packageId"]),

    // ── runtime (Operate): a test message, an event ─────────────────────
    send: action("SendMessageDialog", "SendMessage", ["flowId"], function (f) {
      return compact({ flowId: f.flowId, payload: f.payload, sender: f.sender.trim(), correlationId: f.correlationId.trim(),
        channel: "ui" });
    }, { result: "showSent" }),
    publish: action("PublishEventDialog", "PublishEvent", ["topic"], function (f) {
      return compact({ topic: f.topic.trim(), payload: f.payload });
    }, { result: "showPublished" }),

    // ── API management (Develop) ────────────────────────────────────────
    apiProxy: resource("ApiProxyDialog", "ApiProxies", ["name", "basePath", "targetEndpoint"], function (p) {
      return lists(p, ["policies", "tags"]);
    }),
    apiProduct: resource("ApiProductDialog", "ApiProducts", ["name"], function (p, edit) {
      lists(p, ["apiProxyIds", "environments", "oauthScopes"]);
      p.isPublic = !!p.isPublic;
      return numbers(p, ["quotaPerMinute"], edit);
    }),

    // ── event mesh (Develop) ────────────────────────────────────────────
    queue: resource("QueueDialog", "MessageQueues", ["name"], function (p, edit) {
      return numbers(p, ["maxMessages", "maxMessageSizeKb", "retentionHours"], edit);
    }),
    subscription: resource("SubscriptionDialog", "TopicSubscriptions", ["queueId", "name", "topicPattern"]),

    // ── B2B (Develop) ───────────────────────────────────────────────────
    partner: resource("PartnerDialog", "TradingPartners", ["name"], function (p) {
      lists(p, ["agreements"]);
      p.active = !!p.active;
      return p;
    }),

    // ── integration (Configure) ─────────────────────────────────────────
    webhook: resource("WebhookDialog", "Webhooks", ["name", "url", "events"], function (p) {
      p.events = models.list(p.events);
      p.active = !!p.active;
      return p;
    }),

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
      numbers(p, ["maxFlows", "maxMessagesPerDay", "maxApiProxies"], edit);
      if (edit) {
        delete p.adminUser; // only at onboarding
      }
      return p;
    }, ["adminUser"])
  };
});
