sap.ui.define([
  "uim/alertnotification/model/models"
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

  /** Text lists of the form → arrays. */
  function lists(names, then) {
    return function (p, edit) {
      names.forEach(function (n) { p[n] = models.list(p[n]); });
      return then ? then(p, edit) : p;
    };
  }

  /**
   * A maintained resource: create with a compact payload (POST), change
   * with every editable member (PATCH): empty texts and lists clear
   * optional values. omit: members that are never sent (computed or
   * changed by an action of their own).
   */
  function resource(fragment, set, required, transform, omit) {
    return {
      fragment: fragment, set: set, required: required,
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var p = without(f, ["edit"].concat(omit || []));
        if (transform) {
          p = transform(p, !!f.edit);
        }
        return f.edit ? without(p, ["id"]) : compact(p);
      }
    };
  }

  /** The event members of the event form (without the preview result). */
  function eventPayload(f) {
    var p = compact(without(f, ["preview"]));
    p.tags = models.tags(f.tags);
    if (!p.tags.length) {
      delete p.tags;
    }
    return p;
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. result: controller method that shows the
   * result of an action instead of the generic toast.
   */
  return {
    // routing configuration (Configure)
    condition: resource("ConditionDialog", "Conditions", ["name", "propertyKey", "predicate"],
      lists(["labels"], function (p) {
        if (p.propertyKey !== "tag") {
          p.tagKey = "";
        }
        if (models.NO_VALUE.indexOf(p.predicate) >= 0) {
          p.propertyValue = "";
        }
        return p;
      })),
    // the state of an action and a subscription changes via SetActionState / SetSubscriptionState (Operate)
    action: resource("ActionDialog", "Actions", ["name", "type"], lists(["labels"], function (p, edit) {
      if (p.type === "store") {
        p.destination = "";
      }
      if (edit) {
        delete p.state;
      }
      return p;
    })),
    subscription: resource("SubscriptionDialog", "Subscriptions", ["name", "conditionIds", "actionIds"],
      lists(["conditionIds", "actionIds", "labels"], function (p, edit) {
        if (edit) {
          delete p.state;
        }
        return p;
      })),
    // send an event (Produce): POST /Events, routed at once; the same dialog
    // previews the routing (PreviewRouting, Read; nothing is sent)
    event: { fragment: "EventDialog", set: "Events", required: ["eventType", "subject"], createdText: "eventSent",
      payload: eventPayload },
    // pause the routing of a subscription (Operate)
    snooze: { fragment: "SnoozeDialog", required: ["id", "minutes"], result: "showSnoozed",
      action: function () { return "SnoozeSubscription"; },
      payload: function (f) { return { id: f.id, minutes: models.number(f.minutes) }; } },
    // identity and access management (Admin)
    role: resource("RoleDialog", "Roles", ["id", "name", "scopes"], lists(["scopes"])),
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
