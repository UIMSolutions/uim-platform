sap.ui.define([
  "uim/eventmesh/model/models"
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
  var DISPLAY = ["edit"];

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

  /** Number fields: empty ones are left to the backend (create) or become 0 (change). */
  function numbers(p, names, edit) {
    names.forEach(function (name) {
      var n = models.number(p[name]);
      p[name] = n === undefined && edit ? 0 : n;
    });
    return p;
  }

  /** A resource of the mesh (Manage): number fields, list fields and members fixed after the create. */
  function mesh(fragment, set, required, numberFields, listFields, immutable, references) {
    var def = resource(fragment, set, required, function (p, edit) {
      numbers(p, numberFields, edit);
      listFields.forEach(function (name) { p[name] = models.list(p[name]); });
      return p;
    }, immutable);
    def.references = references || [];
    return def;
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields (a list or a function of the form), payload builder and the
   * reference fields that depend on the chosen broker. result: controller
   * method that shows the result of an action instead of the generic toast.
   */
  return {
    broker: mesh("BrokerDialog", "BrokerServices", ["name"], ["maxConnections", "maxQueueDepth", "maxMessageSize"], []),
    queue: mesh("QueueDialog", "Queues", ["brokerServiceId", "name"], ["maxMsgSpoolUsage", "maxBindCount", "maxMsgSize",
      "maxRedeliveryCount", "maxTtl"], [], ["brokerServiceId"], ["deadMessageQueue"]),
    topic: mesh("TopicDialog", "Topics", ["brokerServiceId", "name", "topicString"], ["maxMessageSize"], [],
      ["brokerServiceId", "topicString"]),
    subscription: mesh("SubscriptionDialog", "Subscriptions", function (f) {
      return ["brokerServiceId", "name", f.topicId ? "topicId" : "topicFilter"].concat(
        f.subscriptionType === "queueBased" ? ["queueId"] : []);
    }, ["maxRedeliveryCount", "maxTtl"], [], ["brokerServiceId"], ["topicId", "queueId", "applicationId"]),
    schema: mesh("SchemaDialog", "EventSchemas", ["name", "version", "schemaContent"], [], []),
    application: mesh("ApplicationDialog", "EventApplications", ["brokerServiceId", "name"], ["maxConnections"],
      ["publishTopics", "subscribeTopics"], ["brokerServiceId"]),
    bridge: mesh("BridgeDialog", "MeshBridges", ["name", "sourceServiceId", "targetServiceId"],
      ["maxTtl", "retryCount", "retryDelay"], ["topicSubscriptions", "queueBindings"],
      ["sourceServiceId", "targetServiceId"]),
    // messaging (Publish): to a topic of a broker or directly to a queue
    publish: { fragment: "PublishDialog", result: "showPublished", references: ["queueId", "publisherId"],
      required: function (f) {
        return [f.destination === "queue" ? "queueId" : "topicString", "brokerServiceId", "payload"];
      },
      action: function () { return "PublishMessage"; },
      payload: function (f) {
        var p = without(f, ["destination", f.destination === "queue" ? "topicString" : "queueId"]);
        return compact(numbers(p, ["timeToLive"], false));
      } },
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
      numbers(p, ["maxBrokers", "maxQueues", "maxMessagesPerDay", "maxUsers"], edit);
      if (edit) {
        delete p.adminUser; // only at onboarding
      }
      return p;
    }, ["adminUser"])
  };
});
