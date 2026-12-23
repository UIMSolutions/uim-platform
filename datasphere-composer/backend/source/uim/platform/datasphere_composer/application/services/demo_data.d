/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content for an empty tenant: three providers (one pending), three
/// data products with schemas, source configurations, mappings and
/// overlapping customer records, three unification rules — and a first
/// composition run that merges the records into customer profiles.
module uim.platform.datasphere_composer.application.services.demo_data;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(ComposerPorts ports, TenantId t, UserId actor, long now = 0) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.providers.list(t, system).length > 0 || ports.rules.list(t, system).length > 0)
    throw ComposerException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;
  auto modeler = Caller.system("mia.modeler");

  void provider(string id, string name, string systemType, string status, string url, string region, string description) {
    ProviderInput i;
    i.name = name;
    i.systemType = systemType;
    i.status = status;
    i.connectionUrl = url;
    i.region = region;
    i.description = description;
    ports.providers.create(createCommand(t, modeler, id, i));
    r.providers++;
  }

  void product(string id, string providerId, string name, string namespace, string schema, string description) {
    ProductInput i;
    i.providerId = providerId;
    i.name = name;
    i.namespace = namespace;
    i.schema = schema;
    i.description = description;
    ports.products.create(createCommand(t, modeler, id, i));
    r.dataProducts++;
  }

  void rule(string id, string name, int priority, string model, string[] attributes, bool unique, int threshold,
    string description) {
    RuleInput i;
    i.name = name;
    i.priority = priority;
    i.model = model;
    i.identifierAttributes = attributes;
    i.unique_ = unique;
    i.matchThreshold = threshold;
    i.description = description;
    ports.rules.create(createCommand(t, modeler, id, i));
    r.rules++;
  }

  void config(string id, string productId, string rank, string timestampField, string timestampFormat) {
    ConfigInput i;
    i.dataProductId = productId;
    i.qualityRank = rank;
    i.timestampField = timestampField;
    i.timestampFormat = timestampFormat;
    ports.configs.create(createCommand(t, modeler, id, i));
  }

  void mapping(string configId, string source, string target, string transformation = "none", int order = 0) {
    MappingInput i;
    i.configId = configId;
    i.sourceAttributeName = source;
    i.targetAttributeName = target;
    i.transformation = transformation;
    i.sortOrder = order;
    ports.mappings.create(createCommand(t, modeler, "", i));
  }

  void ingest(string productId, string records, string key) {
    IngestRequest i;
    i.tenantId = t;
    i.caller = modeler;
    i.dataProductId = productId;
    i.records = records;
    i.externalIdAttribute = key;
    r.records += ports.records.ingest(i).records;
  }

  provider("s4", "S/4HANA Cloud", "s4hanaCloud", "active", "https://my-s4.example.com", "eu10",
    "Business partners of the ERP system");
  provider("c4c", "Sales Cloud", "salesCloud", "active", "https://my-sales.example.com", "eu10",
    "Accounts and contacts of sales");
  provider("shop", "Commerce Cloud", "commerceCloud", "pending", "https://shop.example.com", "us10",
    "Web shop customers (connection pending)");

  product("bp", "s4", "Business Partners", "sap.s4.businesspartner",
    `[{"name":"BusinessPartner","dataType":"string","required":true},{"name":"FirstName"},{"name":"LastName"},`
    ~ `{"name":"EmailAddress"},{"name":"PhoneNumber"},{"name":"StreetName"},{"name":"HouseNumber"},{"name":"CityName"},`
    ~ `{"name":"PostalCode"},{"name":"Country"},{"name":"ChangedAt","dataType":"dateTime"}]`,
    "Persons of the business partner master");
  product("accounts", "c4c", "Accounts", "sap.sales.account",
    `[{"name":"AccountID","dataType":"string","required":true},{"name":"Name"},{"name":"Email"},{"name":"Mobile"},`
    ~ `{"name":"City"},{"name":"Zip"},{"name":"CountryCode"},{"name":"Company"},{"name":"LastChanged","dataType":"integer"}]`,
    "Individual customers of sales");
  product("webcustomers", "shop", "Web Customers", "sap.commerce.customer",
    `[{"name":"uid","required":true},{"name":"email"},{"name":"name"}]`, "Registered shop customers");

  rule("email", "E-mail address", 10, "deterministic", ["email"], true, 90,
    "One e-mail address per customer; equal addresses are the same customer");
  rule("phone", "Phone number", 20, "deterministic", ["phone"], false, 90, "Equal phone numbers (digits only)");
  rule("name-zip", "Name and postal code", 30, "probabilistic", ["fullName", "postalCode"], false, 85,
    "Similar names in the same postal code area");

  config("bp-config", "bp", "high", "ChangedAt", "iso");
  mapping("bp-config", "BusinessPartner", "externalId");
  mapping("bp-config", "FirstName", "firstName", "trim");
  mapping("bp-config", "LastName", "lastName", "trim");
  mapping("bp-config", "EmailAddress", "email", "lower");
  mapping("bp-config", "PhoneNumber", "phone");
  mapping("bp-config", "StreetName", "street", "none", 50);
  mapping("bp-config", "HouseNumber", "street", "none", 51);
  mapping("bp-config", "CityName", "city");
  mapping("bp-config", "PostalCode", "postalCode");
  mapping("bp-config", "Country", "countryCode", "upper");

  config("accounts-config", "accounts", "medium", "LastChanged", "unixSeconds");
  mapping("accounts-config", "Name", "fullName", "trim");
  mapping("accounts-config", "Email", "email", "lower");
  mapping("accounts-config", "Mobile", "phone");
  mapping("accounts-config", "City", "city");
  mapping("accounts-config", "Zip", "postalCode");
  mapping("accounts-config", "CountryCode", "countryCode", "upper");
  mapping("accounts-config", "Company", "company");

  config("web-config", "webcustomers", "low", "", "iso");
  mapping("web-config", "email", "email", "lower");
  mapping("web-config", "name", "fullName");

  ingest("bp", `[`
    ~ `{"BusinessPartner":"1000001","FirstName":"Anna","LastName":"Schmidt","EmailAddress":"Anna.Schmidt@example.de","PhoneNumber":"+49 30 1234567","StreetName":"Unter den Linden","HouseNumber":"5","CityName":"Berlin","PostalCode":"10117","Country":"de","ChangedAt":"2026-11-02T09:00:00Z"},`
    ~ `{"BusinessPartner":"1000002","FirstName":"Jonas","LastName":"Weber","EmailAddress":"jonas.weber@example.de","PhoneNumber":"+49 89 7654321","StreetName":"Marienplatz","HouseNumber":"1","CityName":"München","PostalCode":"80331","Country":"de","ChangedAt":"2026-10-15T14:30:00Z"},`
    ~ `{"BusinessPartner":"1000003","FirstName":"Lea","LastName":"Fischer","EmailAddress":"lea.fischer@example.de","CityName":"Hamburg","PostalCode":"20095","Country":"de","ChangedAt":"2026-09-01T08:00:00Z"},`
    ~ `{"BusinessPartner":"1000004","FirstName":"Paul","LastName":"Becker","PhoneNumber":"+49 221 555000","CityName":"Köln","PostalCode":"50667","Country":"de","ChangedAt":"2026-12-01T12:00:00Z"}`
    ~ `]`, "BusinessPartner");
  ingest("accounts", `[`
    ~ `{"AccountID":"A-77","Name":"Anna Schmidt","Email":"anna.schmidt@example.de","Mobile":"+49 151 2223334","City":"Berlin","Zip":"10117","CountryCode":"DE","Company":"Schmidt Consulting","LastChanged":1765000000},`
    ~ `{"AccountID":"A-78","Name":"Jonas Weber","Mobile":"0049 89 7654321","City":"Muenchen","Zip":"80331","CountryCode":"DE","LastChanged":1764000000},`
    ~ `{"AccountID":"A-79","Name":"Paul Bekker","City":"Köln","Zip":"50667","CountryCode":"DE","Company":"Becker GmbH","LastChanged":1766000000},`
    ~ `{"AccountID":"A-80","Name":"Mia Wagner","Email":"mia.wagner@example.de","City":"Leipzig","Zip":"04109","CountryCode":"DE","LastChanged":1765500000}`
    ~ `]`, "AccountID");
  ingest("webcustomers", `[{"uid":"w-1","email":"anna.schmidt@example.de","name":"Anna S."}]`, "uid");

  StartRunRequest run;
  run.tenantId = t;
  run.caller = Caller.system("oliver.operator");
  run.name = "Initial composition";
  run.description = "Demo content";
  r.profiles = ports.compose.start(run).createdProfiles;
  return r;
}
