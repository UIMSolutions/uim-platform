sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** The KPIs of the Statistics singleton shown on the overview (without the admin figures). */
  var KPIS = ["openFreightOrders", "freightOrdersInTransit", "openShipments", "openDeliveries", "overdueDeliveries",
    "openWarehouseOrders", "openWarehouseTasks", "confirmedTasksLast24h", "activeCarriers", "warehouses"];

  /** KPIs only administrators see (the backend counts users and the audit log). */
  var ADMIN_KPIS = ["users", "lockedUsers", "warningsLast24h"];

  /** Value lists of the selects (the domain enumerations of the backend). */
  var LISTS = {
    carrierStatuses: ["active", "inactive", "suspended"],
    transportModes: ["road", "rail", "sea", "air", "inlandWaterway"],
    locationTypes: ["warehouse", "distributionCenter", "plant", "hub", "port", "customer", "supplier"],
    locationStatuses: ["active", "inactive"],
    directions: ["outbound", "inbound"],
    freightOrderStatuses: ["draft", "planned", "inTransit", "delivered", "cancelled"],
    shipmentStatuses: ["created", "inProgress", "shipped", "delivered", "cancelled"],
    deliveryStatuses: ["created", "picking", "packed", "shipped", "delivered", "cancelled"],
    warehouseOrderStatuses: ["created", "released", "inProgress", "completed", "cancelled"],
    warehouseTaskTypes: ["picking", "packing", "putaway", "transfer", "counting"],
    warehouseTaskStatuses: ["created", "queued", "inProgress", "confirmed", "cancelled"]
  };

  /**
   * Status networks of the backend (domain/services/transitions.d): status
   * action → current status → allowed next statuses. The status dialog offers
   * only these; the backend checks them again (and the scopes: cancelling
   * needs Plan).
   */
  var TRANSITIONS = {
    SetCarrierStatus: {
      active: ["inactive", "suspended"], inactive: ["active", "suspended"], suspended: ["active", "inactive"]
    },
    SetFreightOrderStatus: {
      draft: ["planned", "cancelled"], planned: ["draft", "inTransit", "cancelled"], inTransit: ["delivered"]
    },
    SetShipmentStatus: {
      created: ["inProgress", "cancelled"], inProgress: ["shipped", "cancelled"], shipped: ["delivered"]
    },
    SetDeliveryStatus: {
      created: ["picking", "cancelled"], picking: ["packed", "cancelled"], packed: ["shipped", "cancelled"],
      shipped: ["delivered"]
    },
    SetWarehouseOrderStatus: {
      created: ["released", "cancelled"], released: ["inProgress", "cancelled"], inProgress: ["completed", "cancelled"]
    },
    SetWarehouseTaskStatus: {
      created: ["queued", "inProgress", "cancelled"], queued: ["inProgress", "cancelled"],
      inProgress: ["confirmed", "cancelled"]
    }
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,
    TRANSITIONS: TRANSITIONS,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). List valued
     * members (transport modes, roles, scopes) are edited as text; numbers
     * as texts of the inputs. An empty document number takes the next one of
     * the number range.
     */
    emptyForms: function () {
      return {
        carrier: { id: "", name: "", description: "", code: "", status: "active", transportModes: "road",
          contactEmail: "", contactPhone: "", street: "", postalCode: "", city: "", country: "", taxId: "", edit: false },
        location: { id: "", name: "", description: "", code: "", locationType: "warehouse", status: "active",
          street: "", postalCode: "", city: "", country: "", edit: false },
        freightOrder: { id: "", number: "", description: "", originLocationId: "", destinationLocationId: "",
          carrierId: "", transportMode: "road", weightKg: "", volumeM3: "", plannedDeparture: "", plannedArrival: "",
          edit: false },
        shipment: { id: "", number: "", description: "", direction: "outbound", freightOrderId: "", locationId: "",
          partnerId: "", partnerName: "", trackingNumber: "", plannedDate: "", edit: false },
        delivery: { id: "", number: "", description: "", direction: "outbound", shipmentId: "", locationId: "",
          partnerId: "", partnerName: "", deliveryAddress: "", plannedDate: "", edit: false },
        deliveryItem: { id: "", deliveryId: "", itemNumber: "", productId: "", productDescription: "", quantity: "",
          unit: "PC", weightKg: "", volumeM3: "", edit: false },
        warehouseOrder: { id: "", number: "", description: "", deliveryId: "", locationId: "", assignedTo: "",
          dueAt: "", edit: false },
        warehouseTask: { id: "", number: "", taskType: "picking", warehouseOrderId: "", sourceBin: "",
          destinationBin: "", productId: "", productDescription: "", quantity: "", unit: "PC", assignedTo: "",
          edit: false },
        // action dialogs
        status: { action: "", id: "", number: "", current: "", status: "", message: "", targets: [] },
        confirm: { id: "", number: "", productId: "", plannedQuantity: 0, quantity: "", unit: "", destinationBin: "",
          needsBin: false },
        // identity and access management
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false }
      };
    },

    /** Allowed next statuses of a status action (empty for final or unknown statuses). */
    targets: function (action, status) {
      return ((TRANSITIONS[action] || {})[status] || []).slice();
    },

    /** UI state: page, tab, filters, dialog forms, value lists, profile. */
    createViewModel: function () {
      var lists = {};
      Object.keys(LISTS).forEach(function (k) { lists[k] = items(LISTS[k]); });
      return new JSONModel({
        busy: false,
        page: "overview",
        pageTitle: "",
        tab: "",
        foStatus: "",
        foCarrier: "",
        shipmentStatus: "",
        shipmentFreightOrder: "",
        deliveryStatus: "",
        deliveryOverdue: false,
        deliveryShipment: "",
        itemDelivery: "",
        woStatus: "",
        taskStatus: "",
        taskOrder: "",
        carrierStatus: "",
        locationType: "",
        logSeverity: "",
        logCategory: "",
        password: { current: "", next: "", repeat: "" },
        profile: { displayName: "", email: "", language: "en" },
        lists: lists,
        form: this.emptyForms()
      });
    },

    /** "a, b; c" or lines → ["a", "b", "c"] (short lists). */
    list: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/[\n,;]/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** A number input: "1,5" / "1.5" → 1.5; "" → undefined (left to the backend); NaN → the text (rejected there). */
    number: function (text) {
      if (typeof text === "number") {
        return text;
      }
      var t = String(text === undefined || text === null ? "" : text).trim().replace(",", ".");
      if (!t) {
        return undefined;
      }
      var n = Number(t);
      return isNaN(n) ? t : n;
    },

    /** Path of an entity with a string key: "/Carriers('c')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
