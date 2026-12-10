/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant, created through the driving ports so
/// every business rule applies: four certificates (the truststore of an
/// ERP host, a root CA, a client keystore that expires soon and an expired
/// one), two fragments (production credentials, German language) and ten
/// destinations covering every type (HTTP, RFC, MAIL, LDAP, TCP), the
/// on-premise route, the common authentications (basic, OAuth2 client
/// credentials, JWT bearer, client certificate), a service instance
/// destination and an inactive one. No connection is checked.
module uim.platform.destination.application.services.demo_data;

import std.base64 : Base64;
import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// openssl req -x509 -newkey ec … -subj "/C=DE/O=UIM Demo/CN=erp.example.com" -days 3650
enum string demoServerCertificate = "-----BEGIN CERTIFICATE-----
MIIBtjCCAV2gAwIBAgICEjQwCgYIKoZIzj0EAwIwOjELMAkGA1UEBhMCREUxETAP
BgNVBAoMCFVJTSBEZW1vMRgwFgYDVQQDDA9lcnAuZXhhbXBsZS5jb20wHhcNMjYx
MjA5MjAyODExWhcNMzYxMjA2MjAyODExWjA6MQswCQYDVQQGEwJERTERMA8GA1UE
CgwIVUlNIERlbW8xGDAWBgNVBAMMD2VycC5leGFtcGxlLmNvbTBZMBMGByqGSM49
AgEGCCqGSM49AwEHA0IABLXjbUSiKKWMETaPlfG+1nmG1htZqwyfCvxb01VvqAQG
zxRUspjfUq1zxPNEddrIGkkYHL/PlrR2oqva71EbPDijUzBRMB0GA1UdDgQWBBSA
2zAi8Q4tOALEpoh+ilNLv2JzwTAfBgNVHSMEGDAWgBSA2zAi8Q4tOALEpoh+ilNL
v2JzwTAPBgNVHRMBAf8EBTADAQH/MAoGCCqGSM49BAMCA0cAMEQCIDBn/axWMTAM
2Vh9L+0O3eDmuTc+VGDkxnQryV7OJ0t1AiApQO36E52MSLghCzzE4og+dk2eSUV1
ixpVgrIPcsurDg==
-----END CERTIFICATE-----
";

/// The demo root CA (valid until 2052).
enum string demoRootCertificate = "-----BEGIN CERTIFICATE-----
MIIB1TCCAXygAwIBAgIBATAKBggqhkjOPQQDAjBJMQswCQYDVQQGEwJERTERMA8G
A1UECgwIVUlNIERlbW8xDDAKBgNVBAsMA1BLSTEZMBcGA1UEAwwQVUlNIERlbW8g
Um9vdCBDQTAgFw0yNjEyMDkyMDI4MTdaGA8yMDUyMTIxMjIwMjgxN1owSTELMAkG
A1UEBhMCREUxETAPBgNVBAoMCFVJTSBEZW1vMQwwCgYDVQQLDANQS0kxGTAXBgNV
BAMMEFVJTSBEZW1vIFJvb3QgQ0EwWTATBgcqhkjOPQIBBggqhkjOPQMBBwNCAAT7
SC6vz3cBsUWMl0HcciUwy3IU+H9xR6umMfPidyKxRdyKvPebg9V8OznQlbUEEgEE
gVn8+qA5VQgZfecpnX6go1MwUTAdBgNVHQ4EFgQU5Nna/VlXgt0mMKL/qFb2MlO0
FsswHwYDVR0jBBgwFoAU5Nna/VlXgt0mMKL/qFb2MlO0FsswDwYDVR0TAQH/BAUw
AwEB/zAKBggqhkjOPQQDAgNHADBEAiAftCNUn5NmaflG/uMqc93puGCd08+123Ow
AZnChbwQZAIgCl/StsJFtP6UrTV4+p/KMAIMgVAaRP7BORrrgH0l9fI=
-----END CERTIFICATE-----
";

SeedResult seedDemoData(DstPorts ports, TenantId t, UserId actor, long now = 0) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.destinations.list(t, system).length > 0)
    throw DstException.ruleViolation("rule.seedNotEmpty", t.value);
  if (now == 0)
    now = nowStdTime();
  SeedResult r;
  auto admin = Caller.system("dana.admin");

  // ── certificates ────────────────────────────────────────────────────────
  void certificate(string id, string name, string description, string kind, string format, string content,
    string password = "", string subject = "", long validTo = 0) {
    CertificateInput i;
    i.name = name;
    i.description = description;
    i.kind = kind;
    i.format_ = format;
    i.content = content;
    i.password = password;
    i.subject = subject;
    i.issuer = subject.length ? "CN=UIM Demo Root CA, OU=PKI, O=UIM Demo, C=DE" : "";
    i.validFrom = validTo ? isoTimeText(plusDays(validTo, -365)) : "";
    i.validTo = validTo ? isoTimeText(validTo) : "";
    ports.certificates.create(createCommand(t, admin, id, i));
    r.certificates++;
  }

  string keystoreBytes(string label) {
    return Base64.encode(cast(const(ubyte)[])("UIM demo keystore (not a real PKCS#12): " ~ label)).idup;
  }

  certificate("erp-truststore", "erp-truststore.pem", "Server certificate of the S/4HANA hosts", "truststore", "pem",
    demoServerCertificate);
  certificate("uim-root-ca", "uim-root-ca.pem", "Root CA of the partner network", "truststore", "pem",
    demoRootCertificate);
  certificate("partner-client", "partner-client.p12", "Client certificate for the partner API (renewal pending)",
    "keystore", "p12", keystoreBytes("partner-client"), "changeit", "CN=uim-client, O=UIM Demo, C=DE",
    plusDays(now, 12));
  certificate("legacy-client", "legacy-client.p12", "Client certificate of the retired pricing system", "keystore",
    "p12", keystoreBytes("legacy-client"), "changeit", "CN=legacy-pricing, O=UIM Demo, C=DE", plusDays(now, -20));

  // ── fragments ───────────────────────────────────────────────────────────
  FragmentInput prod;
  prod.name = "prod-credentials";
  prod.description = "Production host and communication user";
  prod.url = "https://s4.prod.example.com/sap/opu/odata/sap/API_SALES_ORDER_SRV";
  prod.user = "S4_COMM_PROD";
  prod.password = "Prod-Secret-2026";
  prod.properties = ["sap-client=300"];
  ports.fragments.create(createCommand(t, admin, "prod-credentials", prod));
  FragmentInput german;
  german.name = "german-language";
  german.description = "Texts of the remote system in German";
  german.properties = ["URL.queries.sap-language=DE"];
  ports.fragments.create(createCommand(t, admin, "german-language", german));
  r.fragments = 2;

  // ── destinations ────────────────────────────────────────────────────────
  void destination(string id, DestinationInput i) {
    ports.destinations.create(createCommand(t, admin, id, i));
    r.destinations++;
  }

  DestinationInput d(string name, string type, string url, string authentication, string description) {
    DestinationInput i;
    i.name = name;
    i.destinationType = type;
    i.url = url;
    i.authentication = authentication;
    i.description = description;
    return i;
  }

  auto sales = d("S4HANA_Sales", "HTTP", "https://s4.dev.example.com/sap/opu/odata/sap/API_SALES_ORDER_SRV",
    "BasicAuthentication", "Sales orders of the S/4HANA development system");
  sales.user = "S4_COMM";
  sales.password = "Dev-Secret-2026";
  sales.trustStoreId = "erp-truststore";
  sales.properties = ["sap-client=100", "WebIDEEnabled=true", "WebIDEUsage=odata_abap",
    "HTML5.DynamicDestination=true"];
  destination("s4hana-sales", sales);

  auto instance = d("S4HANA_Sales", "HTTP", "https://s4.qa.example.com/sap/opu/odata/sap/API_SALES_ORDER_SRV",
    "BasicAuthentication", "The workflow instance reads the QA system");
  instance.user = "S4_COMM_QA";
  instance.password = "Qa-Secret-2026";
  instance.level = "serviceInstance";
  instance.serviceInstance = "workflow-prod";
  instance.fragments = ["german-language"];
  instance.properties = ["sap-client=200"];
  destination("s4hana-sales-workflow", instance);

  auto rfc = d("ERP_RFC", "RFC", "", "BasicAuthentication", "ECC 6.0 through the Cloud Connector in Walldorf");
  rfc.proxyType = "OnPremise";
  rfc.locationId = "WDF";
  rfc.user = "RFC_USER";
  rfc.password = "Rfc-Secret-2026";
  rfc.properties = ["jco.client.ashost=erp.internal", "jco.client.sysnr=00", "jco.client.client=100",
    "jco.destination.pool_capacity=5"];
  destination("erp-rfc", rfc);

  auto sf = d("SuccessFactors_API", "HTTP", "https://api.successfactors.example.com/odata/v2",
    "OAuth2ClientCredentials", "Employee central (technical user)");
  sf.clientId = "sf-integration";
  sf.clientSecret = "Sf-Client-Secret-2026";
  sf.tokenServiceUrl = "https://api.successfactors.example.com/oauth/token";
  destination("successfactors-api", sf);

  auto graph = d("Graph_OnBehalf", "HTTP", "https://graph.example.com/v1.0", "OAuth2JWTBearer",
    "Calendar of the business user (principal propagation by token exchange)");
  graph.clientId = "uim-graph";
  graph.clientSecret = "Graph-Client-Secret-2026";
  graph.tokenServiceUrl = "https://login.example.com/oauth2/v2.0/token";
  destination("graph-onbehalf", graph);

  auto partner = d("Partner_mTLS", "HTTP", "https://partner.example.com/api/v2", "ClientCertificateAuthentication",
    "Order exchange with mutual TLS");
  partner.keyStoreId = "partner-client";
  partner.trustStoreId = "uim-root-ca";
  partner.properties = ["URL.headers.X-Partner-Id=UIM-4711"];
  destination("partner-mtls", partner);

  auto ldap = d("Corporate_LDAP", "LDAP", "ldaps://ldap.example.com:636", "BasicAuthentication",
    "User directory (read only)");
  ldap.user = "cn=reader,dc=example,dc=com";
  ldap.password = "Ldap-Secret-2026";
  ldap.properties = ["ldap.basedn=dc=example,dc=com"];
  destination("corporate-ldap", ldap);

  auto smtp = d("SMTP_Relay", "MAIL", "", "BasicAuthentication", "Outbound mail");
  smtp.user = "noreply@example.com";
  smtp.password = "Smtp-Secret-2026";
  smtp.properties = ["mail.transport.protocol=smtp", "mail.smtp.host=smtp.example.com", "mail.smtp.port=587",
    "mail.smtp.starttls.enable=true"];
  destination("smtp-relay", smtp);

  destination("postgres-reporting", d("Postgres_Reporting", "TCP", "db.internal.example.com:5432",
    "NoAuthentication", "Reporting database (TCP through the connectivity proxy)"));

  auto legacy = d("Legacy_Pricing", "HTTP", "https://pricing.legacy.example.com/api", "ClientCertificateAuthentication",
    "Retired pricing system");
  legacy.keyStoreId = "legacy-client";
  legacy.status = "inactive";
  destination("legacy-pricing", legacy);
  return r;
}
