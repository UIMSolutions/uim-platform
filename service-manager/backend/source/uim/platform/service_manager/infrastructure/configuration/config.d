/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Typed configuration.
///
/// Precedence (lowest → highest):
///   built-in defaults → config/default.json → config/<UIM_PROFILE>.json
///   → SERVICE_MANAGER_<KEY> environment variables (e.g. SERVICE_MANAGER_PORT,
///     SERVICE_MANAGER_DATA_FILE) → Cloud Foundry (PORT, VCAP_SERVICES)
///   → explicit overrides (CLI/GUI options)
module uim.platform.service_manager.infrastructure.configuration.config;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

enum string configEnvPrefix = "SERVICE_MANAGER";

struct ServiceManagerConfig {
  string serviceName = "uim-service-manager";
  string serviceVersion = "3.1.0";
  string host = "0.0.0.0";
  ushort port = 8113;
  string storage = "memory"; /// memory | file
  string dataFile = "data/service-manager.json";
  string defaultTenant = "default";
  string restPath = "/api/v1/service-manager";
  string odataPath = "/odata/v4/service-manager";
  size_t maxPageSize = 200;
  size_t maxRequestBytes = 4 * 1024 * 1024; /// largest request body
  string defaultLanguage = "en"; /// language of messages without Accept-Language (supportedLanguages)
  string authMode = "open"; /// open | jwt (built-in login); an XSUAA binding always wins
  string jwtSecret; /// HS256 secret of the built-in login (>= 32 characters; "" = random per start)
  long tokenTtlSeconds = 3600;
  string adminUser = "admin"; /// created on the first start in jwt mode
  string adminPassword; /// "" = generated and logged once
  uint passwordIterations = 120_000; /// PBKDF2 rounds
  ServiceManagerPolicy policy;
  string frontendDir = "../frontend";
  string consolePath = "/ui"; /// web console (tabler.io, htmx); "" or "off" = none
  string filesDir; /// contents of the file storage; "" = "files" next to the dataFile
  long maxFileMb = 20; /// largest stored file
  long fileQuotaMb = 500; /// file storage per tenant, 0 = unlimited
  string tlsCertFile; /// PEM certificate chain; with tlsKeyFile: HTTPS
  string tlsKeyFile;
  bool syncProvisioning = true;
  string brokerApiVersion = "2.17";
  uint brokerTimeoutSeconds = 10;
  uint catalogSyncMinutes; /// 0 = no background sync
  string[] catalogSyncTenants = ["default"];

  Json raw; /// the merged document (incl. "services" from VCAP_SERVICES)
  string[] sources; /// where values came from (for diagnostics)

  bool usesTls() const {
    return tlsCertFile.length > 0;
  }

  /// Where the file storage keeps its contents.
  string filesDirectory() const {
    import std.path : buildPath, dirName;

    return filesDir.length ? filesDir : buildPath(dirName(dataFile), "files");
  }

  /// Largest upload request: a file and its form fields.
  size_t maxUploadBytes() const {
    return cast(size_t)(policy.maxFileBytes + 1024 * 1024);
  }

  /// Effective configuration with secrets masked.
  Json toMaskedJson() @trusted {
    auto j = raw.clone;
    foreach (secret; ["jwtSecret", "adminPassword"])
      if (secret in j && j[secret].type == Json.Type.string && j[secret].get!string.length)
        j[secret] = "***";
    if ("services" in j)
      j["services"] = "*** (" ~ j["services"].length.to!string ~ " bound services)";
    return j;
  }
}

/// Built-in defaults as JSON (also the set of keys env vars may override).
Json defaultConfigJson() {
  ServiceManagerConfig d;
  auto j = Json.emptyObject;
  j["serviceName"] = d.serviceName;
  j["serviceVersion"] = d.serviceVersion;
  j["host"] = d.host;
  j["port"] = d.port;
  j["storage"] = d.storage;
  j["dataFile"] = d.dataFile;
  j["defaultTenant"] = d.defaultTenant;
  j["restPath"] = d.restPath;
  j["odataPath"] = d.odataPath;
  j["maxPageSize"] = d.maxPageSize;
  j["maxRequestBytes"] = d.maxRequestBytes;
  j["defaultLanguage"] = d.defaultLanguage;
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
  j["frontendDir"] = d.frontendDir;
  j["consolePath"] = d.consolePath;
  j["filesDir"] = d.filesDir;
  j["maxFileMb"] = d.maxFileMb;
  j["fileQuotaMb"] = d.fileQuotaMb;
  j["tlsCertFile"] = d.tlsCertFile;
  j["tlsKeyFile"] = d.tlsKeyFile;
  j["syncProvisioning"] = d.syncProvisioning;
  j["brokerApiVersion"] = d.brokerApiVersion;
  j["brokerTimeoutSeconds"] = d.brokerTimeoutSeconds;
  j["catalogSyncMinutes"] = d.catalogSyncMinutes;
  auto tenants = Json.emptyArray;
  foreach (t; d.catalogSyncTenants)
    tenants ~= Json(t);
  j["catalogSyncTenants"] = tenants;
  return j;
}

/// Load the layered configuration.
ServiceManagerConfig loadServiceManagerConfig(Json[string] overrides = null, string configDir = "config") @trusted {
  import std.file : exists;
  import std.path : buildPath;

  auto j = loadServiceConfiguration(configEnvPrefix, defaultConfigJson(), configDir);
  foreach (k, v; overrides)
    j[k] = v;

  ServiceManagerConfig c;
  c.raw = j;
  c.sources = ["defaults"];
  if (exists(buildPath(configDir, "default.json")))
    c.sources ~= buildPath(configDir, "default.json");
  c.sources ~= configEnvPrefix ~ "_* env";
  if (overrides.length)
    c.sources ~= "command line";

  c.serviceName = text(j, "serviceName", c.serviceName);
  c.serviceVersion = text(j, "serviceVersion", c.serviceVersion);
  c.host = text(j, "host", c.host);
  c.port = cast(ushort) number(j, "port", c.port);
  c.storage = text(j, "storage", c.storage);
  c.dataFile = text(j, "dataFile", c.dataFile);
  c.defaultTenant = text(j, "defaultTenant", c.defaultTenant);
  c.restPath = "/" ~ text(j, "restPath", c.restPath).strip("/");
  c.odataPath = "/" ~ text(j, "odataPath", c.odataPath).strip("/");
  c.maxPageSize = cast(size_t) number(j, "maxPageSize", c.maxPageSize);
  c.maxRequestBytes = cast(size_t) number(j, "maxRequestBytes", c.maxRequestBytes);
  c.defaultLanguage = text(j, "defaultLanguage", c.defaultLanguage).strip.toLower;
  c.authMode = text(j, "authMode", c.authMode).strip.toLower;
  if (flag(j, "requireAuthentication", false)) // compatibility: requireAuthentication = built-in login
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
  c.policy.providerTenant = c.defaultTenant;
  c.frontendDir = text(j, "frontendDir", c.frontendDir);
  auto console = text(j, "consolePath", c.consolePath).strip.strip("/");
  c.consolePath = console.length && console != "off" ? "/" ~ console : ""; // an empty environment variable counts as unset
  c.filesDir = text(j, "filesDir", c.filesDir);
  c.maxFileMb = number(j, "maxFileMb", c.maxFileMb);
  c.fileQuotaMb = number(j, "fileQuotaMb", c.fileQuotaMb);
  c.policy.maxFileBytes = c.maxFileMb * 1024 * 1024;
  c.policy.fileQuotaBytes = c.fileQuotaMb * 1024 * 1024;
  c.tlsCertFile = text(j, "tlsCertFile", c.tlsCertFile);
  c.tlsKeyFile = text(j, "tlsKeyFile", c.tlsKeyFile);
  c.syncProvisioning = flag(j, "syncProvisioning", c.syncProvisioning);
  c.brokerApiVersion = text(j, "brokerApiVersion", c.brokerApiVersion);
  c.brokerTimeoutSeconds = cast(uint) number(j, "brokerTimeoutSeconds", c.brokerTimeoutSeconds);
  c.catalogSyncMinutes = cast(uint) number(j, "catalogSyncMinutes", c.catalogSyncMinutes);
  if ("catalogSyncTenants" in j && j["catalogSyncTenants"].type == Json.Type.array) {
    c.catalogSyncTenants = null;
    foreach (t; j["catalogSyncTenants"])
      if (t.type == Json.Type.string)
        c.catalogSyncTenants ~= t.get!string;
  }
  validateConfig(c);
  return c;
}

void validateConfig(const ServiceManagerConfig c) {
  enforce(c.port > 0, "port must be > 0");
  enforce(["memory", "file"].canFind(c.storage), "storage must be 'memory' or 'file', not '" ~ c.storage ~ "'");
  enforce(c.defaultTenant.length > 0, "defaultTenant must not be empty");
  enforce(c.restPath != c.odataPath, "restPath and odataPath must differ");
  foreach (used; [c.restPath, c.odataPath, "/app", "/auth", "/health"])
    enforce(c.consolePath != used, "consolePath '" ~ c.consolePath ~ "' is already used");
  enforce(c.maxFileMb >= 1 && c.maxFileMb <= 1024, "maxFileMb must be between 1 and 1024");
  enforce(c.fileQuotaMb >= 0, "fileQuotaMb must not be negative");
  enforce((c.tlsCertFile.length > 0) == (c.tlsKeyFile.length > 0), "tlsCertFile and tlsKeyFile belong together");
  enforce(supportedLanguages.canFind(c.defaultLanguage), "defaultLanguage must be one of " ~ supportedLanguages.join(", "));
  enforce(["open", "jwt"].canFind(c.authMode), "authMode must be 'open' or 'jwt', not '" ~ c.authMode ~ "'");
  enforce(c.jwtSecret.length == 0 || c.jwtSecret.length >= 32, "jwtSecret must have at least 32 characters");
  enforce(c.maxRequestBytes >= 4096, "maxRequestBytes must be at least 4096");
  enforce(c.tokenTtlSeconds >= 60 && c.tokenTtlSeconds <= 7 * 86_400, "tokenTtlSeconds must be between 60 and 604800");
  enforce(c.passwordIterations >= 1000, "passwordIterations must be at least 1000");
  enforce(isValidId(c.adminUser), "adminUser '" ~ c.adminUser ~ "' is not a valid user name");
  enforce(c.policy.minPasswordLength >= 8, "minPasswordLength must be at least 8");
  enforce(c.policy.logRetentionDays >= 1 && c.policy.logRetentionDays <= 3650, "logRetentionDays must be between 1 and 3650");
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
  o["storage"] = "memory";
  o["port"] = 9001;
  o["odataPath"] = "odata/v4/sm/";
  auto c = loadServiceManagerConfig(o, "/nonexistent");
  assert(c.port == 9001 && c.storage == "memory" && c.odataPath == "/odata/v4/sm");
  assert(c.toMaskedJson()["port"].get!long == 9001);
  assert(c.consolePath == "/ui" && c.filesDirectory == "data/files" && !c.usesTls);
  assert(c.authMode == "open" && c.policy.providerTenant == "default");
  o["consolePath"] = "off";
  assert(loadServiceManagerConfig(o, "/nonexistent").consolePath == "");
  o["requireAuthentication"] = true;
  o["adminPassword"] = "correct horse";
  c = loadServiceManagerConfig(o, "/nonexistent");
  assert(c.authMode == "jwt" && c.toMaskedJson()["adminPassword"].get!string == "***");
}
