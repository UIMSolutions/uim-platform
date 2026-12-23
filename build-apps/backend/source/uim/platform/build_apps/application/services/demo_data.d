/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content for an empty tenant: a palette of UI components and three
/// applications — one released, one with warnings, one whose build fails.
module uim.platform.build_apps.application.services.demo_data;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(BuildAppsPorts ports, TenantId t, UserId actor, long now = 0) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.applications.list(t, system).length > 0 || ports.components.list(t, system).length > 0)
    throw BuildAppsException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;
  auto designer = Caller.system("dana.developer");

  void component(string id, string name, string category, string description, string properties = "",
    string status = "active") {
    ComponentInput i;
    i.name = name;
    i.category = category;
    i.description = description;
    i.properties = properties;
    i.status = status;
    ports.components.create(createCommand(t, designer, id, i));
    r.components++;
  }

  void application(string id, ApplicationInput i) {
    i.owner = "dana.developer";
    ports.applications.create(createCommand(t, designer, id, i));
    r.applications++;
  }

  string page(string app, string id, string name, string type, string tree, string route = "") {
    PageInput i;
    i.applicationId = app;
    i.name = name;
    i.pageType = type;
    i.componentTree = tree;
    i.route = route;
    return ports.pages.create(createCommand(t, designer, id, i)).id.value;
  }

  void entity(string app, string id, string name, string fields, string key = "id") {
    EntityInput i;
    i.applicationId = app;
    i.name = name;
    i.fields = fields;
    i.primaryKey = key;
    i.status = "active";
    ports.entities.create(createCommand(t, designer, id, i));
  }

  void connection(string id, ConnectionInput i) {
    ports.connections.create(createCommand(t, designer, id, i));
  }

  void flow(string app, string id, string name, string trigger, string nodes, string connections, string pageId = "") {
    FlowInput i;
    i.applicationId = app;
    i.name = name;
    i.trigger = trigger;
    i.nodes = nodes;
    i.connections = connections;
    i.pageId = pageId;
    ports.flows.create(createCommand(t, designer, id, i));
  }

  void member(string app, string user, string name, string role, string status = "active") {
    MemberInput i;
    i.applicationId = app;
    i.userId = user;
    i.displayName = name;
    i.role = role;
    i.status = status;
    ports.members.create(createCommand(t, designer, "", i));
  }

  AppBuild build(string app, string target) {
    StartBuildRequest b;
    b.tenantId = t;
    b.caller = designer;
    b.applicationId = app;
    b.buildTarget = target;
    r.builds++;
    return ports.builds.start(b);
  }

  component("text", "Text", "basic", "A paragraph or heading", `{"text":"","level":"body"}`);
  component("button", "Button", "basic", "Starts a logic flow", `{"label":"","type":"primary"}`);
  component("container", "Container", "layout", "Groups components in rows or columns", `{"direction":"column","gap":8}`);
  component("input-field", "Input Field", "input", "One line of text with label and validation", `{"label":"","required":false}`);
  component("list", "List", "display", "Repeats a card for every record", `{"entity":"","pageSize":20}`);
  component("card", "Card", "display", "Title, subtitle and an image", `{"title":"","subtitle":""}`);
  component("camera", "Camera", "media", "Takes a photo on mobile devices", `{"quality":0.8}`, "experimental");
  component("bar-chart", "Bar Chart", "chart", "Compares values of categories", `{"entity":"","value":""}`);
  component("old-table", "Classic Table", "display", "Replaced by List", "", "deprecated");

  // released: web and mobile, with a destination and two flows
  ApplicationInput service;
  service.name = "Field Service";
  service.description = "Service technicians see their orders, report the work and add photos";
  service.appType = "webAndMobile";
  service.status = "active";
  service.version_ = "1.4.0";
  service.iconUrl = "/app/css/logo.svg";
  service.defaultLanguage = "en";
  service.supportedLanguages = ["en", "de"];
  service.themeConfig = `{"primaryColor":"#0a6ed1","darkMode":true}`;
  service.globalVariables = `{"currentOrder":null}`;
  application("field-service", service);
  auto orders = page("field-service", "fs-orders", "Orders", "list",
    `[{"component":"container","children":[{"component":"text","props":{"text":"My orders","level":"title"}},`
    ~ `{"component":"list","props":{"entity":"fs-order"},"children":[{"component":"card"}]}]}]`);
  page("field-service", "fs-order-detail", "Order", "detail",
    `[{"component":"card"},{"component":"camera"},{"component":"button","props":{"label":"Report work"}}]`, "/orders/:id");
  page("field-service", "fs-dashboard", "Dashboard", "dashboard", `[{"component":"bar-chart","props":{"entity":"fs-order"}}]`);
  entity("field-service", "fs-order", "Service Order",
    `[{"name":"id","type":"text","required":true},{"name":"customer","type":"text"},{"name":"dueDate","type":"date"},`
    ~ `{"name":"done","type":"boolean"},{"name":"photos","type":"list"}]`);
  ConnectionInput s4;
  s4.applicationId = "field-service";
  s4.name = "S/4HANA Service";
  s4.connectionType = "sapBtpDestination";
  s4.destinationName = "S4_SERVICE";
  s4.basePath = "/sap/opu/odata4/sap/api_serviceorder";
  s4.status = "connected";
  s4.authMethod = "sapBtpAuth";
  connection("fs-s4", s4);
  flow("field-service", "fs-load", "Load orders", "pageMount",
    `[{"id":"get","type":"httpRequest","connection":"fs-s4"},{"id":"store","type":"setEntity","entity":"fs-order"}]`,
    `[{"from":"get","to":"store"}]`, orders);
  flow("field-service", "fs-report", "Report work", "componentEvent",
    `[{"id":"post","type":"httpRequest","connection":"fs-s4"},{"id":"back","type":"openPage","page":"fs-orders"}]`,
    `[{"from":"post","to":"back"}]`);
  member("field-service", "tom.tester", "Tom Tester", "tester");
  member("field-service", "vera.viewer", "Vera Viewer", "viewer", "invited");
  auto release = build("field-service", "webAndMobile");
  ports.builds.deploy(t, release.id, "https://field-service.example.com", designer);

  // builds with warnings
  ApplicationInput portal;
  portal.name = "Supplier Portal";
  portal.description = "Suppliers confirm purchase orders and upload invoices";
  portal.appType = "web";
  portal.status = "active";
  application("supplier-portal", portal);
  page("supplier-portal", "sp-login", "Login", "login",
    `[{"component":"input-field","props":{"label":"User"}},{"component":"button","props":{"label":"Log on"}}]`);
  page("supplier-portal", "sp-purchase-orders", "Purchase Orders", "list", `[{"component":"old-table"}]`);
  entity("supplier-portal", "sp-purchase-order", "Purchase Order",
    `[{"name":"number","type":"text"},{"name":"amount","type":"number"},{"name":"confirmed","type":"boolean"}]`, "number");
  ConnectionInput rest;
  rest.applicationId = "supplier-portal";
  rest.name = "Procurement API";
  rest.connectionType = "restApi";
  rest.baseUrl = "https://procurement.example.com/api";
  rest.headers = `{"Accept":"application/json"}`;
  rest.status = "disconnected";
  connection("sp-api", rest);
  build("supplier-portal", "web");

  // the build fails: unknown component, entity without fields, connection without address
  ApplicationInput warehouse;
  warehouse.name = "Warehouse Picker";
  warehouse.description = "Guides pickers through the warehouse (work in progress)";
  warehouse.appType = "mobile";
  application("warehouse-picker", warehouse);
  page("warehouse-picker", "wp-scan", "Scan", "form", `[{"component":"barcode-scanner"},{"component":"button"}]`);
  entity("warehouse-picker", "wp-item", "Item", "", "");
  ConnectionInput incomplete;
  incomplete.applicationId = "warehouse-picker";
  incomplete.name = "Warehouse System";
  incomplete.connectionType = "odata";
  connection("wp-ewm", incomplete);
  build("warehouse-picker", "android");
  return r;
}
