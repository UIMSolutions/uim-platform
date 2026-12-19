/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant, created through the driving ports so
/// every business rule applies: three integration packages (order to cash,
/// procure to pay with EDI, HR master data), flows in every runtime state
/// (started, started with undeployed changes, failed deployment, not
/// deployed), message mappings, processed messages (completed, failed and
/// retried), API proxies along the lifecycle and an API product, event mesh
/// queues with subscriptions and published events (one queue full), trading
/// partners, two webhooks (one failing: its simulated endpoint answers 503)
/// and two service accounts.
module uim.platform.integration_suite.application.services.demo_data;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(IsuPorts ports, TenantId t, UserId actor, long now = 0) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.packages.list(t, system).length > 0)
    throw IsuException.ruleViolation("rule.seedNotEmpty", t.value);
  if (now == 0)
    now = nowStdTime();
  SeedResult r;
  auto dana = Caller.system("dana.developer");
  auto otto = Caller.system("otto.operator");
  auto erp = Caller.system("s4-erp");

  // ── webhooks (first: they receive the events of the demo) ─────────────────
  ports.webhooks.create(createCommand(t, dana, "ops-alerting", WebhookInput("Operations alerting",
      "Alerting of the integration operations team", "https://alerts.example.com/hooks/integration",
      ["flow.deploymentFailed", "message.failed", "queue.full"], true)));
  ports.webhooks.create(createCommand(t, dana, "api-portal", WebhookInput("API portal",
      "Refreshes the developer portal (the endpoint is down)", "https://portal.example.com/down/refresh",
      ["api.published", "api.retired"], true)));
  r.webhooks = 2;

  // ── packages ────────────────────────────────────────────────────────────
  ports.packages.create(createCommand(t, dana, "order-to-cash", PackageInput("Order to Cash",
      "Sales orders, deliveries and invoices between CRM, webshop and SAP S/4HANA",
      "Replicates sales orders from the webshop and the CRM into SAP S/4HANA and reports deliveries and invoices back.",
      "1.2.0", "UIM", "Sales", ["sales", "s4hana", "webshop"], "released")));
  ports.packages.create(createCommand(t, dana, "procure-to-pay-edi", PackageInput("Procure to Pay (EDI)",
      "Purchase orders and invoices with suppliers over EDIFACT and AS2",
      "B2B scenarios with the suppliers: ORDERS out, INVOIC in, DESADV in.", "2.0.1", "UIM", "B2B",
      ["b2b", "edifact", "as2"], "released")));
  ports.packages.create(createCommand(t, dana, "hr-master-data", PackageInput("HR Master Data",
      "Employee replication from SuccessFactors to payroll and identity management", "", "0.9.0", "UIM", "HR",
      ["hr", "successfactors"], "draft")));
  r.packages = 3;

  // ── mappings ────────────────────────────────────────────────────────────
  ports.mappings.create(createCommand(t, dana, "webshop-order-to-orders05", MappingInput("order-to-cash",
      "Webshop order to ORDERS05", "Maps the JSON order of the webshop onto the IDoc ORDERS05", "1.1.0", "active",
      "JSON", "IDoc", "WebshopOrder", "ORDERS05",
      "E1EDK01/BELNR = orderNumber\nE1EDKA1/PARTN = customer.id\nE1EDP01/MENGE = items[].quantity\nE1EDP19/IDTNR = items[].sku")));
  ports.mappings.create(createCommand(t, dana, "orders05-to-edifact", MappingInput("procure-to-pay-edi",
      "ORDERS05 to EDIFACT ORDERS D.96A", "", "2.0.0", "active", "IDoc", "EDIFACT", "ORDERS05", "ORDERS D.96A",
      "BGM/1004 = E1EDK01/BELNR\nNAD+SU/3039 = E1EDKA1/PARTN\nLIN/7140 = E1EDP19/IDTNR")));
  ports.mappings.create(createCommand(t, dana, "sf-employee-to-payroll", MappingInput("hr-master-data",
      "Employee to payroll record", "Work in progress", "0.1.0", "draft", "XML", "CSV", "CompoundEmployee",
      "PayrollRecord", "personnelNumber = person/person_id_external\nlastName = person/personal_information/last_name")));
  r.mappings = 3;

  // ── flows ───────────────────────────────────────────────────────────────
  ports.flows.create(createCommand(t, dana, "replicate-webshop-orders", FlowInput("order-to-cash",
      "Replicate webshop orders", "Webshop orders become sales orders in SAP S/4HANA", "1.1.0", "inbound", "rest",
      "/webshop/orders", "idoc", "https://s4.example.com/sap/bc/srt/idoc?sap-client=100",
      "webshop-order-to-orders05", ["Content Modifier", "Message Mapping", "Request Reply"], 30)));
  ports.flows.create(createCommand(t, dana, "send-invoices-to-crm", FlowInput("order-to-cash",
      "Send invoices to CRM", "Billing documents of SAP S/4HANA go to the CRM", "1.0.0", "outbound", "idoc",
      "/idoc/invoic", "odata", "https://crm.example.com/odata/v4/Invoices", "", ["Content Modifier", "Router"], 60)));
  ports.flows.create(createCommand(t, dana, "edi-purchase-orders", FlowInput("procure-to-pay-edi",
      "Purchase orders to suppliers", "ORDERS05 from SAP S/4HANA as EDIFACT ORDERS over AS2", "2.0.0", "outbound",
      "idoc", "/idoc/orders", "as2", "https://as2.supplier.example.com/receive", "orders05-to-edifact",
      ["Message Mapping", "EDI Converter", "Encryptor"], 120)));
  ports.flows.create(createCommand(t, dana, "replicate-employees", FlowInput("hr-master-data",
      "Replicate employees", "SuccessFactors Employee Central to payroll", "0.9.0", "outbound", "successFactors",
      "sfsf://compoundEmployee", "sftp", "sftp://payroll.example.com/inbound", "sf-employee-to-payroll",
      ["Message Mapping", "CSV Converter"], 300)));
  ports.flows.create(createCommand(t, dana, "order-status-to-webshop", FlowInput("order-to-cash",
      "Order status to webshop", "Delivery status updates (not deployed yet)", "1.0.0", "outbound", "odata",
      "/s4/deliveries", "rest", "https://shop.example.com/api/order-status", "", ["Content Modifier", "Splitter"],
      30)));
  r.flows = 5;
  ports.flows.deploy(t, IntegrationFlowId("replicate-webshop-orders"), otto);
  ports.flows.deploy(t, IntegrationFlowId("send-invoices-to-crm"), otto);
  ports.flows.deploy(t, IntegrationFlowId("edi-purchase-orders"), otto);
  ports.flows.deploy(t, IntegrationFlowId("replicate-employees"), otto); // mapping is a draft: deployment fails
  // a newer design time version of a started flow
  FlowInput changed;
  changed.version_ = "1.0.1";
  ports.flows.update(updateCommand(t, dana, "send-invoices-to-crm", changed, "version_"));

  // ── messages ────────────────────────────────────────────────────────────
  MessageLog send(string flow, string payload, string correlation, Caller caller) {
    SendMessageCommand c;
    c.tenantId = t;
    c.caller = caller;
    c.flowId = flow;
    c.payload = payload;
    c.correlationId = correlation;
    c.channel = "demo";
    r.messages++;
    return ports.flows.send(c);
  }

  foreach (i; 0 .. 6)
    send("replicate-webshop-orders", `{"orderNumber": "WS-100` ~ i.to!string ~ `", "customer": {"id": "C-17"}, "items": [{"sku": "A-1", "quantity": 2}]}`,
      "WS-100" ~ i.to!string, Caller.system("webshop"));
  send("replicate-webshop-orders", "<order>not JSON</order>", "WS-1006", Caller.system("webshop"));
  auto failed = send("replicate-webshop-orders", `{"orderNumber": "WS-1007", "note": "simulate-error"}`, "WS-1007",
    Caller.system("webshop"));
  foreach (i; 0 .. 3)
    send("send-invoices-to-crm", "<INVOIC02><BELNR>9000" ~ i.to!string ~ "</BELNR></INVOIC02>", "9000" ~ i.to!string,
      erp);
  auto timeout = send("edi-purchase-orders", "<ORDERS05>simulate-timeout</ORDERS05>", "4500017", erp);
  send("edi-purchase-orders", "<ORDERS05><BELNR>4500018</BELNR></ORDERS05>", "4500018", erp);
  // an operator retries the timeout (the receiver answers now) and gives up on the server error
  ports.messages.cancel(t, failed.id, otto);
  ports.messages.retry(t, timeout.id, otto);
  r.messages++;

  // ── API management ──────────────────────────────────────────────────────
  ports.apiProxies.create(createCommand(t, dana, "sales-orders-api", ApiProxyInput("SalesOrders", "Sales Orders API",
      "Read and create sales orders of SAP S/4HANA", "1.0.0", "/sales/orders/v1",
      "https://s4.example.com/sap/opu/odata/sap/API_SALES_ORDER_SRV", ["verifyApiKey", "quota", "spikeArrest"],
      ["sales"], "published")));
  ports.apiProxies.create(createCommand(t, dana, "business-partners-api", ApiProxyInput("BusinessPartners",
      "Business Partner API", "Customers and suppliers", "2.1.0", "/master-data/business-partners/v2",
      "https://s4.example.com/sap/opu/odata/sap/API_BUSINESS_PARTNER", ["oauth", "responseCache", "cors"],
      ["master-data"], "published")));
  ports.apiProxies.create(createCommand(t, dana, "legacy-stock-api", ApiProxyInput("LegacyStock",
      "Stock API (v1)", "Replaced by the material stock API", "1.4.2", "/logistics/stock/v1",
      "https://legacy.example.com/stock", ["verifyApiKey"], ["logistics"], "published")));
  ApiProxyInput deprecate;
  deprecate.status = "deprecated";
  ports.apiProxies.update(updateCommand(t, dana, "legacy-stock-api", deprecate, "status"));
  ports.apiProxies.create(createCommand(t, dana, "returns-api", ApiProxyInput("Returns", "Customer Returns API",
      "Draft for the returns process", "0.1.0", "/sales/returns/v1", "https://s4.example.com/sap/opu/odata/sap/API_CUSTOMER_RETURN_SRV",
      ["oauth", "threatProtection"], ["sales"], "draft")));
  r.apiProxies = 4;
  ports.apiProducts.create(createCommand(t, dana, "sales-apis", ApiProductInput("Sales APIs", "Sales APIs for partners",
      "Sales orders and business partners for the partner portal", ["sales-orders-api", "business-partners-api"],
      ["sandbox", "production"], ["read", "write"], 600, true, "published")));
  ports.apiProducts.create(createCommand(t, dana, "logistics-apis", ApiProductInput("Logistics APIs", "", "",
      ["legacy-stock-api"], ["sandbox"], [], 60, false, "draft")));
  r.apiProducts = 2;

  // ── event mesh ──────────────────────────────────────────────────────────
  ports.queues.create(createCommand(t, dana, "dead-messages", QueueInput("dead-messages",
      "Events that did not fit into their queue", "active", 1000, 1024, 336, "")));
  ports.queues.create(createCommand(t, dana, "crm-orders", QueueInput("crm/orders",
      "Order events for the CRM", "active", 10_000, 1024, 168, "dead-messages")));
  ports.queues.create(createCommand(t, dana, "analytics-sales", QueueInput("analytics/sales",
      "All sales events for analytics (small capacity: full)", "active", 3, 64, 24, "dead-messages")));
  ports.queues.create(createCommand(t, dana, "warehouse-deliveries", QueueInput("warehouse/deliveries",
      "Delivery events for the warehouse (maintenance)", "suspended", 5000, 1024, 168, "")));
  r.queues = 4;
  ports.subscriptions.create(createCommand(t, dana, "crm-order-created", SubscriptionInput("crm-orders",
      "Created orders to CRM", "sales/order/created/>", "active")));
  ports.subscriptions.create(createCommand(t, dana, "analytics-all-sales", SubscriptionInput("analytics-sales",
      "All sales events", "sales/>", "active")));
  ports.subscriptions.create(createCommand(t, dana, "warehouse-deliveries", SubscriptionInput("warehouse-deliveries",
      "Deliveries to the warehouse", "logistics/delivery/*/v1", "active")));
  r.subscriptions = 3;
  PublishEventCommand event;
  event.tenantId = t;
  event.caller = erp;
  foreach (i; 0 .. 4) {
    event.topic = "sales/order/created/v1";
    event.payload = `{"orderNumber": "WS-100` ~ i.to!string ~ `"}`;
    ports.queues.publish(event);
  }
  event.topic = "logistics/delivery/created/v1";
  event.payload = `{"delivery": "80000001"}`;
  ports.queues.publish(event);

  // ── trading partners ────────────────────────────────────────────────────
  ports.partners.create(createCommand(t, dana, "acme-retail", PartnerInput("ACME Retail", "Retail chain (customer)",
      "customer", "EDIFACT", "4012345000009", "GLN", "DE", "Petra Pohl", "edi@acme-retail.example.com",
      ["ORDERS D.96A", "INVOIC D.96A", "DESADV D.96A"], true)));
  ports.partners.create(createCommand(t, dana, "globex-supplies", PartnerInput("Globex Supplies", "Raw materials",
      "supplier", "X12", "123456789", "DUNS", "US", "John Miller", "b2b@globex.example.com", ["850", "810", "856"], true)));
  ports.partners.create(createCommand(t, dana, "nordic-logistics", PartnerInput("Nordic Logistics",
      "Carrier (contract ends this year)", "logisticsProvider", "XML", "7350000000009", "GLN", "SE", "", "", ["IFTSTA"],
      false)));
  r.partners = 3;

  // ── service accounts ────────────────────────────────────────────────────
  ports.accounts.create(createCommand(t, system, "s4-erp", AccountInput("SAP S/4HANA",
      "Sends IDocs and events from SAP S/4HANA", ["Operate"], "active", "")));
  ports.accounts.rotateSecret(t, ServiceAccountId("s4-erp"), system);
  ports.accounts.create(createCommand(t, system, "monitoring-reader", AccountInput("Monitoring reader",
      "Reads the message monitor for the operations dashboards", ["Read"], "active", isoDateText(plusDays(now, 10)))));
  ports.accounts.rotateSecret(t, ServiceAccountId("monitoring-reader"), system);
  r.accounts = 2;
  return r;
}
