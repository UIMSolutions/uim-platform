/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Typed configuration.
///
/// Precedence (lowest → highest):
///   built-in defaults → config/default.json → config/<UIM_PROFILE>.json
///   → DESTINATION_<KEY> environment variables (e.g. DESTINATION_PORT,
///     DESTINATION_STORAGE, DESTINATION_MONGO_URI, DESTINATION_JWT_SECRET,
///     DESTINATION_SECRET_KEY, DESTINATION_AUTH_MODE, DESTINATION_ALLOW_OUTBOUND)
///   → Cloud Foundry (PORT, VCAP_APPLICATION, VCAP_SERVICES: credentials of
///     the user-provided service "destination-config"; a bound MongoDB service
///     provides the mongoUri)
///   → explicit overrides (CLI/GUI options)
module uim.platform.destination.infrastructure.configuration.config;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

enum string configEnvPrefix = "DESTINATION";
/// Name of the optional user-provided service with runtime overrides.
enum string configServiceName = "destination-config";

struct DstConfig {
  string serviceName = "uim-destination";
  string serviceVersion = "2.0.0";
  string host = "0.0.0.0";
  ushort port = 8094;
  StorageOptions storage; /// memory | file | sqlite (database) | mongodb
  string defaultTenant = "default";
  string defaultLanguage = "en"; /// language of messages without Accept-Language
  string apiPath = "/api/v1"; /// REST: <apiPath>/destination/…
  string odataPath = "/odata/v4/destination";
  size_t maxPageSize = 500;
  size_t maxRequestBytes = 1024 * 1024; /// a request body
  string authMode = "open"; /// open | jwt (built-in login); an XSUAA binding always wins
  string jwtSecret; /// HS256 secret of the built-in login (>= 32 characters; "" = random per start)
  long tokenTtlSeconds = 3600;
  string adminUser = "admin"; /// created on first start in jwt mode
  string adminPassword; /// "" = generated and logged once
  uint passwordIterations = 120_000; /// PBKDF2 rounds
  bool persistAuditLog = true; /// audit trail also into the persistent audit log
  string secretKey; /// master key of the secret cipher (>= 32 characters; "" = key file or random)
  string secretKeyFile = "data/destination.key"; /// created on first start (persistent storages without secretKey)
  string frontendDir = "../frontend";
  uint housekeepingIntervalSeconds = 300; /// certificate expiry, re-checks, log retention; 0 = only on demand
  string[] workerTenants = ["default"];
  DstPolicy policy;
  Json raw; /// the merged document (incl. "services" from VCAP_SERVICES)
  string[] sources; /// where values came from (for diagnostics)

  /// Effective configuration with secrets masked.
  Json toMaskedJson() @trusted {
    auto j = raw.clone;
    foreach (secret; ["jwtSecret", "adminPassword", "secretKey"])
      if (secret in j && j[secret].type == Json.Type.string && j[secret].get!string.length)
        j[secret] = "***";
    if ("mongoUri" in j && j["mongoUri"].type == Json.Type.string)
      j["mongoUri"] = maskUriCredentials(j["mongoUri"].get!string);
    if ("services" in j)
      j["services"] = "*** (" ~ j["services"].length.to!string ~ " bound services)";
    return j;
  }
}

/// "mongodb://user:pw@host" → "mongodb://***@host"
string maskUriCredentials(string uri) pure {
  auto scheme = uri.indexOf("://");
  auto at = uri.lastIndexOf('@');
  if (scheme < 0 || at < scheme)
    return uri;
  return uri[0 .. scheme + 3] ~ "***" ~ uri[at .. $];
}

/// Built-in defaults as JSON (also the set of keys env vars may override).
Json defaultConfigJson() {
  DstConfig d;
  auto j = Json.emptyObject;
  j["serviceName"] = d.serviceName;
  j["serviceVersion"] = d.serviceVersion;
  j["host"] = d.host;
  j["port"] = d.port;
  j["storage"] = d.storage.kind;
  j["dataFile"] = d.storage.dataFile;
  j["databaseFile"] = d.storage.databaseFile;
  j["mongoUri"] = d.storage.mongoUri;
  j["mongoDatabase"] = d.storage.mongoDatabase;
  j["defaultTenant"] = d.defaultTenant;
  j["defaultLanguage"] = d.defaultLanguage;
  j["apiPath"] = d.apiPath;
  j["odataPath"] = d.odataPath;
  j["maxPageSize"] = d.maxPageSize;
  j["maxRequestBytes"] = d.maxRequestBytes;
  j["authMode"] = d.authMode;
  j["requireAuthentication"] = false;
  j["jwtSecret"] = "";
  j["tokenTtlSeconds"] = d.tokenTtlSeconds;
  j["adminUser"] = d.adminUser;
  j["adminPassword"] = "";
  j["passwordIterations"] = d.passwordIterations;
  j["maxFailedLogins"] = d.policy.maxFailedLogins;
  j["lockSeconds"] = d.policy.lockSeconds;
  j["minPasswordLength"] = d.policy.minPasswordLength;
  j["logRetentionDays"] = d.policy.logRetentionDays;
  j["certificateWarningDays"] = d.policy.certificateWarningDays;
  j["allowOutbound"] = d.policy.allowOutbound;
  j["connectionTimeoutMs"] = d.policy.connectionTimeoutMs;
  j["recheckHours"] = d.policy.recheckHours;
  j["tokenCacheSeconds"] = d.policy.tokenCacheSeconds;
  j["secretKey"] = "";
  j["secretKeyFile"] = d.secretKeyFile;
  j["persistAuditLog"] = d.persistAuditLog;
  j["frontendDir"] = d.frontendDir;
  j["housekeepingIntervalSeconds"] = d.housekeepingIntervalSeconds;
  auto tenants = Json.emptyArray;
  foreach (t; d.workerTenants)
    tenants ~= Json(t);
  j["workerTenants"] = tenants;
  return j;
}

/// Load the layered configuration.
DstConfig loadDstConfig(Json[string] overrides = null, string configDir = "config") @trusted {
  import std.file : exists;
  import std.path : buildPath;

  auto j = loadServiceConfiguration(configEnvPrefix, defaultConfigJson(), configDir);
  auto provided = serviceCredentials(j, configServiceName);
  if (provided.isObject)
    foreach (k, v; provided.get!(Json[string]))
      j[k] = v;
  foreach (k, v; overrides)
    j[k] = v;

  DstConfig c;
  c.raw = j;
  c.sources = ["defaults"];
  if (exists(buildPath(configDir, "default.json")))
    c.sources ~= buildPath(configDir, "default.json");
  c.sources ~= configEnvPrefix ~ "_* env";
  if (provided.isObject)
    c.sources ~= "VCAP_SERVICES " ~ configServiceName;
  if (overrides.length)
    c.sources ~= "command line";

  c.serviceName = text(j, "serviceName", c.serviceName);
  c.serviceVersion = text(j, "serviceVersion", c.serviceVersion);
  c.host = text(j, "host", c.host);
  c.port = cast(ushort) number(j, "port", c.port);
  c.storage.kind = text(j, "storage", c.storage.kind).strip.toLower;
  if (c.storage.kind == "database")
    c.storage.kind = "sqlite";
  c.storage.dataFile = text(j, "dataFile", c.storage.dataFile);
  c.storage.databaseFile = text(j, "databaseFile", c.storage.databaseFile);
  c.storage.mongoUri = text(j, "mongoUri", c.storage.mongoUri);
  c.storage.mongoDatabase = text(j, "mongoDatabase", c.storage.mongoDatabase);
  // a bound MongoDB service (Cloud Foundry / Kubernetes service binding) wins
  auto mongo = serviceCredentials(j, "mongodb");
  if (mongo.isObject)
    foreach (key; ["uri", "url", "connectionString"])
      if (key in mongo && mongo[key].type == Json.Type.string && mongo[key].get!string.length) {
        c.storage.mongoUri = mongo[key].get!string;
        c.sources ~= "VCAP_SERVICES mongodb";
        break;
      }
  c.defaultTenant = text(j, "defaultTenant", c.defaultTenant);
  c.defaultLanguage = text(j, "defaultLanguage", c.defaultLanguage).strip.toLower;
  c.apiPath = "/" ~ text(j, "apiPath", c.apiPath).strip("/");
  c.odataPath = "/" ~ text(j, "odataPath", c.odataPath).strip("/");
  c.maxPageSize = cast(size_t) number(j, "maxPageSize", c.maxPageSize);
  c.maxRequestBytes = cast(size_t) number(j, "maxRequestBytes", c.maxRequestBytes);
  c.authMode = text(j, "authMode", c.authMode).strip.toLower;
  if (flag(j, "requireAuthentication", false)) // compatibility: requireAuthentication = built-in JWT
    c.authMode = "jwt";
  c.jwtSecret = text(j, "jwtSecret", "");
  c.tokenTtlSeconds = number(j, "tokenTtlSeconds", c.tokenTtlSeconds);
  c.adminUser = text(j, "adminUser", c.adminUser);
  c.adminPassword = text(j, "adminPassword", "");
  c.passwordIterations = cast(uint) number(j, "passwordIterations", c.passwordIterations);
  c.policy.maxFailedLogins = cast(int) number(j, "maxFailedLogins", c.policy.maxFailedLogins);
  c.policy.lockSeconds = number(j, "lockSeconds", c.policy.lockSeconds);
  c.policy.minPasswordLength = cast(size_t) number(j, "minPasswordLength", c.policy.minPasswordLength);
  c.policy.logRetentionDays = number(j, "logRetentionDays", c.policy.logRetentionDays);
  c.policy.certificateWarningDays = number(j, "certificateWarningDays", c.policy.certificateWarningDays);
  c.policy.allowOutbound = flag(j, "allowOutbound", c.policy.allowOutbound);
  c.policy.connectionTimeoutMs = number(j, "connectionTimeoutMs", c.policy.connectionTimeoutMs);
  c.policy.recheckHours = number(j, "recheckHours", c.policy.recheckHours);
  c.policy.tokenCacheSeconds = number(j, "tokenCacheSeconds", c.policy.tokenCacheSeconds);
  c.secretKey = text(j, "secretKey", "");
  c.secretKeyFile = text(j, "secretKeyFile", c.secretKeyFile);
  c.policy.providerTenant = c.defaultTenant;
  c.persistAuditLog = flag(j, "persistAuditLog", c.persistAuditLog);
  c.frontendDir = text(j, "frontendDir", c.frontendDir);
  c.housekeepingIntervalSeconds = cast(uint) number(j, "housekeepingIntervalSeconds", c.housekeepingIntervalSeconds);
  if ("workerTenants" in j && j["workerTenants"].type == Json.Type.array) {
    c.workerTenants = null;
    foreach (t; j["workerTenants"])
      if (t.type == Json.Type.string)
        c.workerTenants ~= t.get!string;
  } else if ("workerTenants" in j && j["workerTenants"].type == Json.Type.string) // env: "a,b"
    c.workerTenants = j["workerTenants"].get!string.split(",").map!(s => s.strip).filter!(s => s.length > 0).array;
  validateConfig(c);
  return c;
}

void validateConfig(const DstConfig c) {
  enforce(c.port > 0, "port must be > 0");
  enforce(["memory", "file", "sqlite", "mongodb"].canFind(c.storage.kind),
    "storage must be 'memory', 'file', 'sqlite' ('database') or 'mongodb', not '" ~ c.storage.kind ~ "'");
  enforce(c.defaultTenant.length > 0, "defaultTenant must not be empty");
  enforce(supportedLanguages.canFind(c.defaultLanguage), "defaultLanguage must be one of " ~ supportedLanguages.join(", "));
  enforce(c.apiPath != c.odataPath, "apiPath and odataPath must differ");
  enforce(c.maxRequestBytes >= 4096, "maxRequestBytes must be at least 4096");
  enforce(["open", "jwt"].canFind(c.authMode), "authMode must be 'open' or 'jwt', not '" ~ c.authMode ~ "'");
  enforce(c.jwtSecret.length == 0 || c.jwtSecret.length >= 32, "jwtSecret must have at least 32 characters");
  enforce(c.tokenTtlSeconds >= 60 && c.tokenTtlSeconds <= 7 * 86_400, "tokenTtlSeconds must be between 60 and 604800");
  enforce(c.passwordIterations >= 1000, "passwordIterations must be at least 1000");
  enforce(isValidId(c.adminUser), "adminUser '" ~ c.adminUser ~ "' is not a valid user name");
  enforce(c.policy.minPasswordLength >= 8, "minPasswordLength must be at least 8");
  enforce(c.policy.logRetentionDays >= 1 && c.policy.logRetentionDays <= 3650, "logRetentionDays must be between 1 and 3650");
  enforce(c.policy.certificateWarningDays >= 1 && c.policy.certificateWarningDays <= 365,
    "certificateWarningDays must be between 1 and 365");
  enforce(c.policy.connectionTimeoutMs >= 100 && c.policy.connectionTimeoutMs <= 60_000,
    "connectionTimeoutMs must be between 100 and 60000");
  enforce(c.policy.recheckHours >= 0 && c.policy.recheckHours <= 720, "recheckHours must be between 0 (never) and 720");
  enforce(c.policy.tokenCacheSeconds >= 0 && c.policy.tokenCacheSeconds <= 86_400,
    "tokenCacheSeconds must be between 0 and 86400");
  enforce(c.secretKey.length == 0 || c.secretKey.length >= 32, "secretKey must have at least 32 characters");
  enforce(c.housekeepingIntervalSeconds <= 86_400, "housekeepingIntervalSeconds must be between 0 and 86400");
}

private string text(Json j, string key, string fallback) {
  return key in j && j[key].type == Json.Type.string ? j[key].get!string : fallback;
}

private long number(Json j, string key, long fallback) {
  if (key !in j)
    return fallback;
  if (j[key].type == Json.Type.int_)
    return j[key].get!long;
  if (j[key].type == Json.Type.float_)
    return cast(long) j[key].get!double;
  return fallback;
}

private bool flag(Json j, string key, bool fallback) {
  return key in j && j[key].type == Json.Type.bool_ ? j[key].get!bool : fallback;
}

///
unittest {
  Json[string] o;
  o["storage"] = "database";
  o["port"] = 9001;
  o["odataPath"] = "odata/v4/dst/";
  o["defaultTenant"] = "provider";
  auto c = loadDstConfig(o, "/nonexistent");
  assert(c.port == 9001 && c.storage.kind == "sqlite" && c.odataPath == "/odata/v4/dst");
  assert(c.policy.providerTenant == "provider" && c.policy.certificateWarningDays == 30 && c.policy.allowOutbound);
  assert(c.authMode == "open" && c.defaultLanguage == "en");
  o["requireAuthentication"] = true;
  assert(loadDstConfig(o, "/nonexistent").authMode == "jwt");
  o.remove("requireAuthentication");
  o["mongoUri"] = "mongodb://ff:secret@db:27017";
  assert(loadDstConfig(o, "/nonexistent").toMaskedJson()["mongoUri"].get!string == "mongodb://***@db:27017");
  o["storage"] = "cassandra";
  bool failed;
  try
    loadDstConfig(o, "/nonexistent");
  catch (Exception)
    failed = true;
  assert(failed);
}
