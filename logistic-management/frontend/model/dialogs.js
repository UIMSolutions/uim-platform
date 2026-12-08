sap.ui.define([
  "uim/logistics/model/models"
], function (models) {
  "use strict";

  /** Strip empty optional values so the backend applies its defaults (number ranges, default unit …). */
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

  /** Number inputs → numbers; an empty input is left out on create and is 0 on PATCH. */
  function numbers(names) {
    return function (p, edit) {
      names.forEach(function (n) {
        var v = models.number(p[n]);
        p[n] = v === undefined ? (edit ? 0 : undefined) : v;
      });
      return p;
    };
  }

  /**
   * A maintained resource: create with a compact payload (POST), change
   * with every editable member (PATCH) — empty texts clear optional values.
   * immutable: members that are sent on create only (document numbers,
   * the delivery of an item, the order of a task, the carrier status).
   */
  function resource(fragment, set, required, transform, immutable) {
    return {
      fragment: fragment, set: set, required: required,
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var p = without(f, ["edit"]);
        if (transform) {
          p = transform(p, !!f.edit);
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
    // master data (Configure)
    carrier: resource("CarrierDialog", "Carriers", ["name", "code"], function (p) {
      p.transportModes = models.list(p.transportModes);
      return p;
    }, ["status"]),
    location: resource("LocationDialog", "Locations", ["name", "code", "locationType"]),
    // documents (Plan)
    freightOrder: resource("FreightOrderDialog", "FreightOrders", ["originLocationId", "destinationLocationId"],
      numbers(["weightKg", "volumeM3"]), ["number"]),
    shipment: resource("ShipmentDialog", "Shipments", ["locationId"], null, ["number"]),
    delivery: resource("DeliveryDialog", "Deliveries", ["locationId"], null, ["number"]),
    deliveryItem: resource("DeliveryItemDialog", "DeliveryItems", ["deliveryId", "productId", "quantity"],
      numbers(["quantity", "weightKg", "volumeM3"]), ["deliveryId"]),
    warehouseOrder: resource("WarehouseOrderDialog", "WarehouseOrders", [], null, ["number"]),
    warehouseTask: resource("WarehouseTaskDialog", "WarehouseTasks", ["warehouseOrderId", "productId", "quantity"],
      numbers(["quantity"]), ["number", "warehouseOrderId"]),
    // status changes (Execute; cancelling Plan; carriers Configure) and task confirmation (Execute)
    status: { fragment: "StatusDialog", required: ["id", "status"], doneText: "statusChanged",
      action: function (f) { return f.action; },
      payload: function (f) {
        var p = { id: f.id, status: f.status };
        if (f.action === "SetFreightOrderStatus" && f.message) {
          p.message = f.message;
        }
        return p;
      } },
    confirm: { fragment: "ConfirmTaskDialog", required: ["id"], doneText: "taskConfirmed",
      action: function () { return "ConfirmWarehouseTask"; },
      payload: function (f) {
        return compact({ id: f.id, quantity: models.number(f.quantity), destinationBin: f.destinationBin });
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
      } }
  };
});
