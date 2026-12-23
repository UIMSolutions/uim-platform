/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content for an empty tenant: one service instance per provider in
/// every interesting state — ready with bindings, awaiting acceptance,
/// rejected and suspended.
module uim.platform.private_link.application.services.demo_data;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(PrivateLinkPorts ports, TenantId t, UserId actor, long now = 0) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.instances.list(t, system).length > 0)
    throw PrivateLinkException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;
  auto network = Caller.system("nina.network");
  auto developer = Caller.system("dev.ops");

  void instance(string id, string name, string provider, string resourceId, string region, string plan,
    string description, string[] labels) {
    InstanceInput i;
    i.name = name;
    i.iaasProvider = provider;
    i.resourceId = resourceId;
    i.region = region;
    i.plan = plan;
    i.description = description;
    i.subaccountId = "sa-" ~ t.value;
    i.labels = labels;
    ports.instances.create(createCommand(t, network, id, i));
    r.instances++;
  }

  void endpoint(string id, string instanceId, string name, string message, string ip = "", string host = "", int port = 0) {
    EndpointInput i;
    i.serviceInstanceId = instanceId;
    i.name = name;
    i.requestMessage = message;
    i.privateIpAddress = ip;
    i.hostname = host;
    i.port = port;
    ports.endpoints.create(createCommand(t, network, id, i));
    r.endpoints++;
  }

  void approve(string id, string ip, string host, int port, string providerId) {
    ports.endpoints.approve(ApproveEndpointRequest(t, network, id, ip, host, port, providerId, "approved by the resource owner"));
  }

  void bind(string instanceId, string applicationId, string name, string description) {
    BindingInput i;
    i.serviceInstanceId = instanceId;
    i.applicationId = applicationId;
    i.name = name;
    i.description = description;
    ports.bindings.create(createCommand(t, developer, "", i));
    r.bindings++;
  }

  // ready, two applications bound (one revoked again)
  instance("orders-db", "Orders Database", "azure",
    "/subscriptions/6f1c2a90-0000-4000-8000-000000000001/resourceGroups/rg-orders/providers/Microsoft.Sql/servers/orders-sql",
    "westeurope", "standard", "Azure SQL server of the order management", ["prod", "sql"]);
  endpoint("pe-orders-db", "orders-db", "pe-orders-sql", "Order management on SAP BTP (subaccount production)");
  approve("pe-orders-db", "10.20.4.12", "orders-sql.privatelink.database.windows.net", 1433,
    "/subscriptions/6f1c2a90-0000-4000-8000-000000000001/resourceGroups/rg-orders/providers/Microsoft.Network/privateEndpoints/pe-btp");
  ports.endpoints.changeStatus(t, PrivateEndpointId("pe-orders-db"), "ready", "DNS record created", network);
  bind("orders-db", "8a1f0c3e-orders-service", "orders-service", "Order service (Cloud Foundry)");
  bind("orders-db", "c47d9b21-reporting", "reporting", "Nightly reporting job");
  auto reporting = ports.bindings.list(t, system).filter!(b => b.applicationId == "c47d9b21-reporting").front;
  ports.bindings.revoke(t, reporting.id, developer);

  // premium: one endpoint awaiting acceptance (address known in advance), one ready
  instance("media-bucket", "Media Storage", "aws", "com.amazonaws.vpce.eu-central-1.vpce-svc-0a1b2c3d4e5f60718",
    "eu-central-1", "premium", "S3 interface endpoint service for product images", ["prod", "storage"]);
  endpoint("pe-media-a", "media-bucket", "pe-media-zone-a", "Product catalog", "10.30.1.25",
    "vpce-0a1b2c-media.s3.eu-central-1.vpce.amazonaws.com", 443);
  approve("pe-media-a", "", "", 0, "vpce-0a1b2c3d4e5f60718");
  ports.endpoints.changeStatus(t, PrivateEndpointId("pe-media-a"), "ready", "", network);
  bind("media-bucket", "1e9b77a0-catalog", "catalog", "Product catalog service");
  endpoint("pe-media-b", "media-bucket", "pe-media-zone-b", "Second availability zone", "10.30.2.25",
    "vpce-0a1b2c-media-b.s3.eu-central-1.vpce.amazonaws.com", 443);

  // the owner rejected the request
  instance("analytics-hana", "Analytics Warehouse", "gcp", "projects/acme-analytics/regions/europe-west3/serviceAttachments/hana-sa",
    "europe-west3", "standard", "Self-managed SAP HANA on Google Cloud", ["analytics"]);
  endpoint("pe-analytics", "analytics-hana", "pe-analytics-hana", "Reporting from SAP BTP");
  ports.endpoints.reject(t, PrivateEndpointId("pe-analytics"), "Project not on the consumer accept list", network);

  // suspended: ready endpoint, but no new bindings
  instance("legacy-erp", "Legacy ERP Gateway", "azure",
    "/subscriptions/6f1c2a90-0000-4000-8000-000000000001/resourceGroups/rg-erp/providers/Microsoft.Network/privateLinkServices/erp-pls",
    "northeurope", "standard", "Private link service in front of the old ERP system", ["legacy"]);
  endpoint("pe-legacy-erp", "legacy-erp", "pe-erp-gateway", "Migration project");
  approve("pe-legacy-erp", "10.40.0.8", "erp-gateway.privatelink.example.com", 44300, "pe-erp-btp");
  ports.endpoints.changeStatus(t, PrivateEndpointId("pe-legacy-erp"), "ready", "", network);
  bind("legacy-erp", "5d0e8c12-migration", "migration", "Data migration tool");
  ports.instances.suspend(t, ServiceInstanceId("legacy-erp"), "Maintenance window of the ERP system", network);
  return r;
}
