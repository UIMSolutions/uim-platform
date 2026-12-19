/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant, created through the driving ports so
/// every business rule applies (real keystore files, generated with
/// openssl and keytool; the demo passwords are "changeit"):
///
///   erp-truststore.jks   account level, JKS: the S/4HANA server
///                        certificate, the partner root CA and a partner
///                        certificate that has expired
///   shop-client.p12      application "web-shop", PKCS#12: client
///                        certificate and its private key
///   shop-client.p12      the same name for the subscription "acme-retail"
///                        of web-shop — shows the lookup order
///   api-signing.pem      account level, PEM: its blocks become entries
///   token-keys.jceks     application "integration", JCEKS: an AES key whose
///                        rotation is due in 12 days
///   partner-2024.jks     a disabled keystore
///
/// plus four stored passwords.
module uim.platform.keystore.application.services.demo_data;

import uim.platform.keystore;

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

/// openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 (the key of demoClientCertificate)
enum string demoClientKey = "-----BEGIN PRIVATE KEY-----
MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgFelCj3qfIVI92mbf
FLpF3+gupy8o5TTMw+CdcJ2aFO2hRANCAAQLwsMqGfBzA1hf44SY/hlOzhvsCO5R
K5jqL+yBI1qdA7Yi20MmX7Qh+iz9Tdzy7SaQDROy518Dj8W+ub9uZRqB
-----END PRIVATE KEY-----
";

/// openssl req -x509 -subj "/C=DE/O=UIM Demo/CN=shop-client" -set_serial 4097 -days 400
enum string demoClientCertificate = "-----BEGIN CERTIFICATE-----
MIIBrzCCAVWgAwIBAgICEAEwCgYIKoZIzj0EAwIwNjELMAkGA1UEBhMCREUxETAP
BgNVBAoMCFVJTSBEZW1vMRQwEgYDVQQDDAtzaG9wLWNsaWVudDAeFw0yNjEyMTkw
MDQzNDlaFw0yODAxMjMwMDQzNDlaMDYxCzAJBgNVBAYTAkRFMREwDwYDVQQKDAhV
SU0gRGVtbzEUMBIGA1UEAwwLc2hvcC1jbGllbnQwWTATBgcqhkjOPQIBBggqhkjO
PQMBBwNCAAQLwsMqGfBzA1hf44SY/hlOzhvsCO5RK5jqL+yBI1qdA7Yi20MmX7Qh
+iz9Tdzy7SaQDROy518Dj8W+ub9uZRqBo1MwUTAdBgNVHQ4EFgQUGXOORiErPTrm
0vYttw95M34kbSMwHwYDVR0jBBgwFoAUGXOORiErPTrm0vYttw95M34kbSMwDwYD
VR0TAQH/BAUwAwEB/zAKBggqhkjOPQQDAgNIADBFAiEA4e3vkJjpTuBvc4DRdcgP
Bz4O8CVpJVpTfBLwAzH9j1ICIF9RME7wf1GUrf0OVrVMP7LTXiclEW3qHGrMgqN7
1tGc
-----END CERTIFICATE-----
";

/// openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:1024 (signing key of the PEM demo keystore)
enum string demoSigningKey = "-----BEGIN PRIVATE KEY-----
MIICdwIBADANBgkqhkiG9w0BAQEFAASCAmEwggJdAgEAAoGBAKzqW3GoS5Ui8DZI
M1ZS3GgBzgCH4SqlUeepxwVlpjX7v07jVPYULrOd/qv43D6F5Dcrp7hyYDxMRy1Z
Be0Fk+wS/yaCpz5uGLajt0R2c8oR7H1HM4lFgH/GD/H6m8tk5po73sehBHmn+18/
ag4tE5IEwNlRAXIK+VglFmMW69QbAgMBAAECgYBJxf9XwZ7ltS9ZaXqFtPqWYVa7
wT1fDYOhXD0uX00HsS3RAYrJJpk6RwlV4+pLvqI8q6J2Pk4yy7R+c4Hku0F9fnEJ
77FfK2g/kzCI7FIhIlfoPbfqyxEr+5zXlaKJGr8xlHL361X0xWlKT2ACGnVhN4vl
uMlTFLqPt91Nq/LcWQJBANxF73uma0XrSWVghRdY2mXWgUBTxLJBbvNlhV7434kz
4sPr/OXc8ezuYYmEl6mC5LC37t9t1q8HQCF+53+gE1UCQQDI9g9GsiuVdtF5oSwm
j0gTDwL/aSuq4JapXco87f/suY2MXELb6hFPA5TmchRe5Hs4ZJtVOvtWQRDlbtYL
zimvAkEAtwyvLXRo5RvYTJTfRT2jkMmnc4upg/D4gPA222u6Z8xkgChWa7cmnJyl
FaDIYCfUYD8aFTa0F5PQ6YUKYHboWQJBAIusaaWrRBuX/7PXz4XlZCTK9Dxs7orP
mieRJnT+vjfcJ4N8xINwxiLyzFT2yS3DA9mII2YznmiuxH2ScXa3DcUCQBXGGs22
pHPql48DQ5ww4CMvuxnipzV8ZOyft+I2+6Mu2EvYXel6mJ/w53Cstba4Z9GbhMog
vf3PCThA5DxVBZQ=
-----END PRIVATE KEY-----
";

/// A v1 certificate of a partner that expired on 2026-03-31.
enum string demoExpiredCertificate = "-----BEGIN CERTIFICATE-----
MIIBdzCCAR0CAhAAMAoGCCqGSM49BAMCMEcxHzAdBgNVBAMMFmxlZ2FjeS5wYXJ0
bmVyLmV4YW1wbGUxFzAVBgNVBAoMDkxlZ2FjeSBQYXJ0bmVyMQswCQYDVQQGEwJE
RTAeFw0yNTAxMDEwMDAwMDBaFw0yNjAzMzEwMDAwMDBaMEcxHzAdBgNVBAMMFmxl
Z2FjeS5wYXJ0bmVyLmV4YW1wbGUxFzAVBgNVBAoMDkxlZ2FjeSBQYXJ0bmVyMQsw
CQYDVQQGEwJERTBZMBMGByqGSM49AgEGCCqGSM49AwEHA0IABAFXb6arKS4zDCJJ
cb2wLWwBeZ28p3pYsfHV7dWo+QhO9rQTzLACbKANNIvYDhciGVHPxG6ybbfvW0B1
gIlkkSUwCgYIKoZIzj0EAwIDSAAwRQIgVFgiqO7X0/EsKOXtVTPUdkL0ZiQFU9pI
q8rcBfzStIkCIQDpCk2vR2Q59zUyZvUQ+GQVO+mH9MhOHRhSadYpaLHKFw==
-----END CERTIFICATE-----
";

/// openssl pkcs12 -export -inkey demoClientKey -in demoClientCertificate -name shop-client -passout pass:changeit
enum string demoClientP12 = "MIIEkwIBAzCCBEkGCSqGSIb3DQEHAaCCBDoEggQ2MIIEMjCCAsIGCSqGSIb3DQEHBqCCArMwggKvAgEAMIICqAYJKoZIhvcN
AQcBMFcGCSqGSIb3DQEFDTBKMCkGCSqGSIb3DQEFDDAcBAjueXPAPcI+2AICCAAwDAYIKoZIhvcNAgkFADAdBglghkgBZQME
ASoEEACPHuXI2NfV9PtYucjQri+AggJAl4CUMUTBuTEn8xAQqcICFbi4Aubi7gq0/hJenOiUbGHgYwIA77u71BN/MyOnxB67
bDj5wMLBz9GwRYZj5mnRJq4ZXG/t+Du6gcn78QnMGLZiijLOHcCCUetsITeJQ3BHtxSXocnpGqXkLjk4+6jC0oIe/zYYwtQw
qiYqDBlus9m7wIQbQy98pR1Yy8z9IgNE9Jdd1warrMOgickD+RQ6NcYlWo0+92OwBrzZ9pMAppahS5ogoeigQa6CU1usznm0
Nh5n0uRczD7wCvTL6MYbdtapSp7yGP8iW634m6mJrSmi1+JsCAMlJ1qPRVIKsfJzxFWoCAdzCri8vwdSMIezV7FYameBKsvh
1ZiBkZ04bkct1FbKLoHVRebHE2GLwn4aibY9ZeSKcbmLdK9xsIkYygZHdKR2/r7/btkiZKYkp9SWZdCUgSVzPBTLhpxO0k8G
Ui7ZFgjsYpiNzFulbd0L5lPgIMpKfLi+xjUr3wZ8PbbyS9M0UWvEXtcamVqaEf54iM3S0WAF6To4AzUWVCeLpXQ3UVq/ZuBH
g3cZbwsDsejZHb+c0S3fLrrc/4VPlq3Xr8cIi+2VcWdF8DieoChjfjAnK3dW70cMMDRsn/XOwkLaTvn/uisLo+JCXkNlkWjq
owypGoHsbftpm8ufyDvX6+sggHK9CRJRa6xE7+hZHBDBl2o6MoAPPnrMreBRg9lMwteo9387c+OpfT2hfCqaL6R3KvKeOmle
QPrFUTpjC+jtKnOa69bNPUamTF4g8wlCMIIBaAYJKoZIhvcNAQcBoIIBWQSCAVUwggFRMIIBTQYLKoZIhvcNAQwKAQKgge8w
gewwVwYJKoZIhvcNAQUNMEowKQYJKoZIhvcNAQUMMBwECEpqTmx42tvEAgIIADAMBggqhkiG9w0CCQUAMB0GCWCGSAFlAwQB
KgQQVBowe8moBHCmQMC70945pwSBkOKNeNNBYveGYCqykK39XiIJC5PyfyKtHgp8JZhHueHOMpX1rHvxLYi5EdQs3K9AISsl
JWluPfOKHHzgK1SUSxfA6/8k8mM1ALLKDxVRPi89o01NFVLoDMAu7+LILr1oqlO7S9gVZ95NrbmiZ/qs0mxIuxW/aaW46I5V
kR+p2xP6ulcTHDZSnvbfVFaDHH2c7jFMMCMGCSqGSIb3DQEJFTEWBBT8byoe76a1mUUulA6yWRdnRTjK+DAlBgkqhkiG9w0B
CRQxGB4WAHMAaABvAHAALQBjAGwAaQBlAG4AdDBBMDEwDQYJYIZIAWUDBAIBBQAEIAB3PiDP1eoCVpLqid8AnQGZ4NJmiIX5
3Rrn4vhf7b2cBAhFMvoS82q1UAICCAA=";

/// keytool -importcert -alias legacy -file demoExpiredCertificate -storetype JKS -storepass changeit
enum string demoTrustJks = "/u3+7QAAAAIAAAABAAAAAgAGbGVnYWN5AAABoovBbWMABVguNTA5AAABezCCAXcwggEdAgIQADAKBggqhkjOPQQDAjBHMR8w
HQYDVQQDDBZsZWdhY3kucGFydG5lci5leGFtcGxlMRcwFQYDVQQKDA5MZWdhY3kgUGFydG5lcjELMAkGA1UEBhMCREUwHhcN
MjUwMTAxMDAwMDAwWhcNMjYwMzMxMDAwMDAwWjBHMR8wHQYDVQQDDBZsZWdhY3kucGFydG5lci5leGFtcGxlMRcwFQYDVQQK
DA5MZWdhY3kgUGFydG5lcjELMAkGA1UEBhMCREUwWTATBgcqhkjOPQIBBggqhkjOPQMBBwNCAAQBV2+mqykuMwwiSXG9sC1s
AXmdvKd6WLHx1e3VqPkITva0E8ywAmygDTSL2A4XIhlRz8Rusm2371tAdYCJZJElMAoGCCqGSM49BAMCA0gAMEUCIFRYIqju
19PxLCjl7VUz1HZC9GYkBVPaSKvK3AX80rSJAiEA6QpNr0dkOfc1Mmb1EPhkFTvph/TITh0YUmnWKWixyhdb0QK2UYzUW38h
OL0OYPTO5/63bw==";

/// keytool -genseckey -alias token-key -keyalg AES -keysize 128 -storetype JCEKS -storepass changeit
enum string demoTokenJceks = "zs7OzgAAAAIAAAABAAAAAwAJdG9rZW4ta2V5AAABoovDUeys7QAFc3IAM2NvbS5zdW4uY3J5cHRvLnByb3ZpZGVyLlNlYWxl
ZE9iamVjdEZvcktleVByb3RlY3Rvcs1XylnnMLtTAgAAeHIAGWphdmF4LmNyeXB0by5TZWFsZWRPYmplY3Q+Nj2mw7dUcAIA
BFsADWVuY29kZWRQYXJhbXN0AAJbQlsAEGVuY3J5cHRlZENvbnRlbnRxAH4AAkwACXBhcmFtc0FsZ3QAEkxqYXZhL2xhbmcv
U3RyaW5nO0wAB3NlYWxBbGdxAH4AA3hwdXIAAltCrPMX+AYIVOACAAB4cAAAABEwDwQI2QGLBKaACK8CAwMNQHVxAH4ABQAA
AJAbCqX2uIv+ccC9fkDol0Fam3RIj9LCGvlfV4gJ7BCaLqqVBDp9I8KOdZv70w2dl+JVurbT7xLAtbHrmfET2iSHWv/jMCvU
LgOmYUTSwUaNOlKgglJBtcP6/dTT9wq+hnPkXJf1gWhBEwZihJ9hC/yRdDXnJsI/s7Tni6ETOEes+Yn6eBSLqO64buDjwsTg
o1p0ABZQQkVXaXRoTUQ1QW5kVHJpcGxlREVTdAAWUEJFV2l0aE1ENUFuZFRyaXBsZURFU44RXi2U5TE7ifKDMxRtTS+H7HQx";

/// 32 raw bytes (AES-256) of the token signing key.
enum string demoTokenKey = "EBESExQVFhcYGRobHB0eHyAhIiMkJSYnKCkqKywtLi8=";

SeedResult seedDemoData(KstPorts ports, TenantId t, UserId actor, long now = 0) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.keystores.list(t, system).length > 0)
    throw KstException.ruleViolation("rule.seedNotEmpty", t.value);
  if (now == 0)
    now = nowStdTime();
  SeedResult r;
  auto admin = Caller.system("dana.admin");

  // ── keystores ───────────────────────────────────────────────────────────
  void keystore(string id, string name, string description, string format, string level, string application,
    string subscription, string content, string password, string status = "active") {
    KeystoreInput i;
    i.name = name;
    i.description = description;
    i.format_ = format;
    i.level = level;
    i.applicationId = application;
    i.subscriptionId = subscription;
    i.content = content;
    i.password = password;
    i.status = status;
    ports.keystores.create(createCommand(t, admin, id, i));
    r.keystores++;
  }

  keystore("erp-truststore", "erp-truststore.jks", "Certificates of the S/4HANA hosts and the partner network", "jks",
    "account", "", "", demoTrustJks, "changeit");
  keystore("shop-client", "shop-client.p12", "Client certificate of the web shop for the payment provider", "p12",
    "application", "web-shop", "", demoClientP12, "changeit");
  keystore("shop-client-acme", "shop-client.p12", "Client certificate of the subscriber ACME Retail", "p12",
    "subscription", "web-shop", "acme-retail", demoClientP12, "changeit");
  keystore("api-signing", "api-signing.pem", "Signing key of the API gateway and the partner root CA", "pem",
    "account", "", "", demoSigningKey ~ demoRootCertificate, "");
  keystore("token-keys", "token-keys.jceks", "Keys that sign the integration tokens", "jceks", "application",
    "integration", "", demoTokenJceks, "changeit");
  keystore("partner-2024", "partner-2024.jks", "Partner certificates of 2024 (replaced)", "jks", "account", "", "",
    demoTrustJks, "changeit", "disabled");

  // ── key entries (the PEM keystore got its entries on upload) ────────────
  void entry(string keystoreId, string alias_, string type, string content, string description,
    string algorithm = "", long validTo = 0) {
    KeyEntryInput i;
    i.keystoreId = keystoreId;
    i.alias_ = alias_;
    i.entryType = type;
    i.content = content;
    i.description = description;
    i.keyAlgorithm = algorithm;
    i.validFrom = validTo ? isoTimeText(plusDays(validTo, -365)) : "";
    i.validTo = validTo ? isoTimeText(validTo) : "";
    i.format_ = type == "secretKey" ? "der" : "pem";
    ports.entries.create(createCommand(t, admin, "", i));
  }

  entry("erp-truststore", "erp-server", "trustedCertificate", demoServerCertificate, "S/4HANA production host");
  entry("erp-truststore", "uim-root-ca", "trustedCertificate", demoRootCertificate, "Root CA of the partner network");
  entry("erp-truststore", "legacy-partner", "trustedCertificate", demoExpiredCertificate,
    "Legacy partner (contract ended)");
  entry("shop-client", "shop-client", "certificate", demoClientCertificate, "Client certificate");
  entry("shop-client", "shop-client-key", "privateKey", demoClientKey, "Private key of the client certificate");
  entry("shop-client-acme", "shop-client", "certificate", demoClientCertificate, "Client certificate of ACME Retail");
  entry("token-keys", "token-key", "secretKey", demoTokenKey, "HMAC key of the integration tokens (rotate yearly)", "",
    plusDays(now, 12));
  r.entries = ports.entries.list(t, system).length;

  // ── stored passwords ────────────────────────────────────────────────────
  void password(string id, string alias_, string application, string keystoreId, string value, string description) {
    KeyPasswordInput i;
    i.alias_ = alias_;
    i.applicationId = application;
    i.keystoreId = keystoreId;
    i.value = value;
    i.description = description;
    ports.passwords.create(createCommand(t, admin, id, i));
    r.passwords++;
  }

  password("erp-truststore", "erp-truststore", "", "erp-truststore", "changeit", "Opens erp-truststore.jks");
  password("shop-client", "shop-client", "web-shop", "shop-client", "changeit", "Opens shop-client.p12");
  password("smtp-relay", "smtp-relay", "web-shop", "", "Smtp-Secret-2026", "Password of the SMTP relay");
  password("token-keys", "token-keys", "integration", "token-keys", "changeit", "Opens token-keys.jceks");
  return r;
}
