/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant: three applications, delivered changes,
/// an activated key user version, an open draft, variants and the
/// personalization of the calling user — created through the driving ports,
/// so every business rule applies.
module uim.platform.ui_flexibility.application.services.demo_data;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(FlxPorts ports, TenantId t, UserId actor) {
  auto system = Caller.system(actor.value);
  if (ports.applications.list(t, system).length > 0)
    throw FlxException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;

  void app(string id, string name, string ns, string description, bool personalization = true, string status = "active") {
    ApplicationInput i;
    i.name = name;
    i.namespace = ns;
    i.description = description;
    i.appVersion = "1.0.0";
    i.owner = "Line of Business";
    i.personalizationEnabled = personalization;
    i.status = status;
    ports.applications.create(createCommand(t, system, id, i));
    r.applications++;
  }

  void change(string appId, string layer, string type, string selector, string content, string controlType = "") {
    ChangeInput i;
    i.applicationId = appId;
    i.layer = layer;
    i.changeType = type;
    i.selector = selector;
    i.controlType = controlType;
    i.content = content;
    ports.changes.create(createCommand(t, system, "", i));
    r.changes++;
  }

  void variant(string appId, string layer, string key, string type, string name, string content, bool isDefault,
    string visibility = "") {
    VariantInput i;
    i.applicationId = appId;
    i.layer = layer;
    i.persistencyKey = key;
    i.variantType = type;
    i.name = name;
    i.content = content;
    i.isDefault = isDefault;
    i.visibility = visibility;
    ports.variants.create(createCommand(t, system, "", i));
    r.variants++;
  }

  app("sales.orders.manage", "Manage Sales Orders", "uim.demo.sales.orders",
    "Create, change and track sales orders");
  app("procurement.po.approve", "Approve Purchase Orders", "uim.demo.procurement.approve",
    "Approve or reject purchase orders of the own cost centers");
  app("hr.leave.request", "My Leave Requests", "uim.demo.hr.leave", "Request leave and see the balance", false, "inactive");

  // delivered content
  change("sales.orders.manage", "VENDOR", "addColumn", "sales--orderTable", `{"property":"NetAmount","index":4}`,
    "sap.m.Table");
  change("procurement.po.approve", "PARTNER", "addFields", "approve--detail--form",
    `{"group":"Supplier","fields":["Rating","Region"]}`, "sap.ui.layout.form.SmartForm");

  // key user adaptation: version 1 (activated)
  change("sales.orders.manage", "CUSTOMER", "rename", "sales--page--title", `{"newText":"Customer Orders"}`, "sap.m.Title");
  change("sales.orders.manage", "CUSTOMER", "hideControl", "sales--filterBar--salesOffice", "{}", "sap.ui.comp.filterbar.FilterItem");
  variant("sales.orders.manage", "CUSTOMER", "sales--filterBar", "filterBar", "Open Orders",
    `{"filters":{"Status":["open","inProcess"]},"columns":["OrderId","Customer","NetAmount"]}`, true);
  auto v1 = ports.versions.draftOf(t, FlexApplicationId("sales.orders.manage"), system, false);
  ports.versions.activate(t, v1.id, system, "Go-live adaptation");
  r.versions++;
  change("procurement.po.approve", "CUSTOMER", "moveControls", "approve--detail--items",
    `{"source":"approve--detail--notes","targetIndex":0}`, "sap.uxap.ObjectPageSection");
  auto p1 = ports.versions.draftOf(t, FlexApplicationId("procurement.po.approve"), system, false);
  ports.versions.activate(t, p1.id, system, "Notes first");
  r.versions++;

  // an open draft on top of version 1
  change("sales.orders.manage", "CUSTOMER", "addFields", "sales--detail--form",
    `{"group":"Delivery","fields":["IncotermsLocation"]}`, "sap.ui.layout.form.SmartForm");
  r.versions++;

  // personalization of the calling user
  variant("sales.orders.manage", "USER", "sales--filterBar", "filterBar", "My Big Orders",
    `{"filters":{"NetAmount":{"gt":10000}},"columns":["OrderId","NetAmount"]}`, true);
  variant("procurement.po.approve", "USER", "approve--list--table", "table", "Urgent first",
    `{"sort":[{"property":"DueDate","descending":false}]}`, false, "public");
  change("sales.orders.manage", "USER", "moveControls", "sales--orderTable--colCustomer", `{"targetIndex":0}`,
    "sap.m.Column");
  PersonalizationInput pi;
  pi.applicationId = "sales.orders.manage";
  pi.controlId = "sales--orderTable";
  pi.aspect = "columns";
  pi.content = `{"visible":["OrderId","Customer","NetAmount","Status"],"widths":{"Customer":"16rem"}}`;
  ports.personalizations.create(createCommand(t, system, "", pi));
  pi.aspect = "sort";
  pi.content = `{"sorters":[{"path":"CreatedAt","descending":true}]}`;
  ports.personalizations.create(createCommand(t, system, "", pi));
  r.personalizations += 2;
  return r;
}
