/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.infrastructure.configuration.config;

import std.file : exists, readText, thisExePath;
import std.path : buildPath, dirName;
import std.process : environment;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Type-safe service configuration.
///
/// Precedence (lowest → highest):
///   1. compiled defaults (this struct)
///   2. config file  (AGENTRY_CONFIG_FILE or config/default.json)
///   3. environment variables (AGENTRY_*, PORT)
///   4. VCAP_SERVICES — credentials of a bound service named/tagged "agentry-config"
struct AgentryConfig {
  string serviceName = "Agentry Service";
  string host = "0.0.0.0";
  ushort port = 8117;
  string logLevel = "info";
  /// "memory" (volatile) or "file" (JSON snapshots in dataDir, shared by server/CLI/GUI)
  string storage = "file";
  string dataDir = "data";
  string defaultTenant = "default";
  string apiPath = "/api/v1/agentry";
  string restPath = "/rest/v1/agentry";
  string odataPath = "/odata/v4/agentry";
  /// Serve the Fiori app from this directory at "/" (local development; "" = off).
  string frontendDir = "../frontend";
  /// Timeout of a backend connectivity test (0 = probing disabled).
  int probeTimeoutSeconds = 5;
  /// Sync watchdog: check every N minutes (0 = off) and fail sessions
  /// running longer than syncTimeoutMinutes.
  int watchdogIntervalMinutes = 0;
  int syncTimeoutMinutes = 60;
  string[] watchdogTenants = ["default"];

  /// "jwt" built-in login, "xsuaa" SAP BTP (selected by an XSUAA binding),
  /// "open" no authentication — local development only.
  string authMode = "jwt";
  /// Signs the session tokens (at least 32 characters). Empty: random per
  /// process, so sessions end with a restart and cannot be shared by instances.
  string jwtSecret;
  int tokenTtlMinutes = 480;
  /// First administrator of the provider tenant. Empty password: a random one is logged once.
  string adminUser = "admin";
  string adminPassword;
  int passwordIterations = 600_000;
  int minPasswordLength = 10;
  int maxFailedLogins = 5;
  int lockMinutes = 15;
  /// Tenant that manages all others ("" = defaultTenant, on BTP the subaccount of the XSUAA instance).
  string providerTenant;
  /// Service that delivers push messages ("" = push disabled).
  string pushGatewayUrl;
  string pushGatewayToken;
  /// Host suffix of subscriber URLs (SaaS registry), e.g. "-agentry.cfapps.eu10.hana.ondemand.com".
  string tenantUrlSuffix;
  /// File storage: directory ("" = <dataDir>/files), largest file and space of a tenant (0 = unlimited).
  string fileDir;
  int maxFileMb = 32;
  int maxStorageMb = 1024;
  /// Web console (tabler.io, htmx) at this path ("" = off).
  string consolePath = "/ui";
  /// Serve HTTPS with this certificate chain and private key (PEM files).
  string tlsCertFile;
  string tlsKeyFile;
  /// From the XSUAA binding.
  string xsuaaVerificationKey;
  string xsuaaAppName;

  /// Where the values came from (for diagnostics).
  string[] sources = ["defaults"];

  /// Apply a flat JSON object of settings.
  void apply(Json values, string source) {
    if (values.type != Json.Type.object)
      return;

    int asInt(Json v) {
      return v.type == Json.Type.string ? v.get!string.to!int : cast(int) v.get!long;
    }

    if (auto v = "serviceName" in values) serviceName = v.get!string;
    if (auto v = "host" in values) host = v.get!string;
    if (auto v = "port" in values) port = cast(ushort) asInt(*v);
    if (auto v = "logLevel" in values) logLevel = v.get!string;
    if (auto v = "storage" in values) storage = v.get!string;
    if (auto v = "dataDir" in values) dataDir = v.get!string;
    if (auto v = "defaultTenant" in values) defaultTenant = v.get!string;
    if (auto v = "apiPath" in values) apiPath = v.get!string;
    if (auto v = "restPath" in values) restPath = v.get!string;
    if (auto v = "odataPath" in values) odataPath = v.get!string;
    if (auto v = "frontendDir" in values) frontendDir = v.get!string;
    if (auto v = "probeTimeoutSeconds" in values) probeTimeoutSeconds = asInt(*v);
    if (auto v = "watchdogIntervalMinutes" in values) watchdogIntervalMinutes = asInt(*v);
    if (auto v = "syncTimeoutMinutes" in values) syncTimeoutMinutes = asInt(*v);
    if (auto v = "authMode" in values) authMode = v.get!string;
    if (auto v = "jwtSecret" in values) jwtSecret = v.get!string;
    if (auto v = "adminUser" in values) adminUser = v.get!string;
    if (auto v = "adminPassword" in values) adminPassword = v.get!string;
    if (auto v = "providerTenant" in values) providerTenant = v.get!string;
    if (auto v = "pushGatewayUrl" in values) pushGatewayUrl = v.get!string;
    if (auto v = "pushGatewayToken" in values) pushGatewayToken = v.get!string;
    if (auto v = "tenantUrlSuffix" in values) tenantUrlSuffix = v.get!string;
    if (auto v = "tokenTtlMinutes" in values) tokenTtlMinutes = asInt(*v);
    if (auto v = "passwordIterations" in values) passwordIterations = asInt(*v);
    if (auto v = "minPasswordLength" in values) minPasswordLength = asInt(*v);
    if (auto v = "maxFailedLogins" in values) maxFailedLogins = asInt(*v);
    if (auto v = "lockMinutes" in values) lockMinutes = asInt(*v);
    if (auto v = "fileDir" in values) fileDir = v.get!string;
    if (auto v = "maxFileMb" in values) maxFileMb = asInt(*v);
    if (auto v = "maxStorageMb" in values) maxStorageMb = asInt(*v);
    if (auto v = "consolePath" in values) consolePath = v.get!string;
    if (auto v = "tlsCertFile" in values) tlsCertFile = v.get!string;
    if (auto v = "tlsKeyFile" in values) tlsKeyFile = v.get!string;
    if (auto v = "watchdogTenants" in values) {
      if (v.type == Json.Type.array) {
        watchdogTenants = null;
        foreach (t; v.get!(Json[]))
          watchdogTenants ~= t.get!string;
      } else if (v.type == Json.Type.string) {
        watchdogTenants = v.get!string.split(",").map!(s => s.strip).filter!(s => s.length > 0).array;
      }
    }
    sources ~= source;
  }

  /// The tenant that manages the tenant registry.
  string provider() const {
    return providerTenant.length ? providerTenant : defaultTenant;
  }

  private static string masked(string secret) {
    return secret.length ? "***" : "";
  }

  string fileStorageDir() const {
    return fileDir.length ? fileDir : buildPath(dataDir, "files");
  }

  bool usesTls() const {
    return tlsCertFile.length > 0;
  }

  bool usesFileStorage() const {
    return storage == "file";
  }

  Json toJson() const {
    auto tenants = Json.emptyArray;
    foreach (t; watchdogTenants)
      tenants ~= Json(t);
    auto origins = Json.emptyArray;
    foreach (s; sources)
      origins ~= Json(s);
    return Json.emptyObject
      .set("serviceName", serviceName)
      .set("host", host)
      .set("port", port)
      .set("logLevel", logLevel)
      .set("storage", storage)
      .set("dataDir", dataDir)
      .set("defaultTenant", defaultTenant)
      .set("apiPath", apiPath)
      .set("restPath", restPath)
      .set("odataPath", odataPath)
      .set("frontendDir", frontendDir)
      .set("probeTimeoutSeconds", probeTimeoutSeconds)
      .set("watchdogIntervalMinutes", watchdogIntervalMinutes)
      .set("syncTimeoutMinutes", syncTimeoutMinutes)
      .set("watchdogTenants", tenants)
      .set("authMode", authMode)
      .set("jwtSecret", masked(jwtSecret))
      .set("tokenTtlMinutes", tokenTtlMinutes)
      .set("adminUser", adminUser)
      .set("adminPassword", masked(adminPassword))
      .set("passwordIterations", passwordIterations)
      .set("minPasswordLength", minPasswordLength)
      .set("maxFailedLogins", maxFailedLogins)
      .set("lockMinutes", lockMinutes)
      .set("providerTenant", provider)
      .set("pushGatewayUrl", pushGatewayUrl)
      .set("pushGatewayToken", masked(pushGatewayToken))
      .set("tenantUrlSuffix", tenantUrlSuffix)
      .set("fileDir", fileStorageDir)
      .set("maxFileMb", maxFileMb)
      .set("maxStorageMb", maxStorageMb)
      .set("consolePath", consolePath)
      .set("tlsCertFile", tlsCertFile)
      .set("tlsKeyFile", tlsKeyFile)
      .set("sources", origins);
  }
}

/// Backwards compatible name.
alias SrvConfig = AgentryConfig;

/// Load configuration with the documented precedence.
AgentryConfig loadConfig() {
  AgentryConfig config;

  // 2. config file
  auto file = locateConfigFile();
  if (file.length > 0) {
    try {
      config.apply(parseJsonString((() @trusted => readText(file))()), file);
    } catch (Exception e) {
      logWarn("agentry: ignoring config file %s: %s", file, e.msg);
    }
  }

  // 3. environment variables
  auto env = Json.emptyObject;
  void fromEnv(string variable, string key) {
    auto value = environment.get(variable, "");
    if (value.length > 0)
      env[key] = value;
  }

  /// For settings where "" means off.
  void fromEnvOrOff(string variable, string key) {
    if (variable in environment)
      env[key] = environment.get(variable, "");
  }

  fromEnv("AGENTRY_SERVICE_NAME", "serviceName");
  fromEnv("AGENTRY_HOST", "host");
  fromEnv("AGENTRY_PORT", "port");
  fromEnv("PORT", "port"); // Cloud Foundry
  fromEnv("AGENTRY_LOG_LEVEL", "logLevel");
  fromEnv("AGENTRY_STORAGE", "storage");
  fromEnv("AGENTRY_DATA_DIR", "dataDir");
  fromEnv("AGENTRY_DEFAULT_TENANT", "defaultTenant");
  fromEnv("AGENTRY_ODATA_PATH", "odataPath");
  fromEnvOrOff("AGENTRY_FRONTEND_DIR", "frontendDir");
  fromEnv("AGENTRY_PROBE_TIMEOUT", "probeTimeoutSeconds");
  fromEnv("AGENTRY_WATCHDOG_INTERVAL", "watchdogIntervalMinutes");
  fromEnv("AGENTRY_SYNC_TIMEOUT", "syncTimeoutMinutes");
  fromEnv("AGENTRY_WATCHDOG_TENANTS", "watchdogTenants");
  fromEnv("AGENTRY_AUTH_MODE", "authMode");
  fromEnv("AGENTRY_JWT_SECRET", "jwtSecret");
  fromEnv("AGENTRY_TOKEN_TTL", "tokenTtlMinutes");
  fromEnv("AGENTRY_ADMIN_USER", "adminUser");
  fromEnv("AGENTRY_ADMIN_PASSWORD", "adminPassword");
  fromEnv("AGENTRY_PASSWORD_ITERATIONS", "passwordIterations");
  fromEnv("AGENTRY_MIN_PASSWORD_LENGTH", "minPasswordLength");
  fromEnv("AGENTRY_MAX_FAILED_LOGINS", "maxFailedLogins");
  fromEnv("AGENTRY_LOCK_MINUTES", "lockMinutes");
  fromEnv("AGENTRY_PROVIDER_TENANT", "providerTenant");
  fromEnv("AGENTRY_PUSH_GATEWAY_URL", "pushGatewayUrl");
  fromEnv("AGENTRY_PUSH_GATEWAY_TOKEN", "pushGatewayToken");
  fromEnv("AGENTRY_TENANT_URL_SUFFIX", "tenantUrlSuffix");
  fromEnv("AGENTRY_FILE_DIR", "fileDir");
  fromEnv("AGENTRY_MAX_FILE_MB", "maxFileMb");
  fromEnv("AGENTRY_MAX_STORAGE_MB", "maxStorageMb");
  fromEnvOrOff("AGENTRY_CONSOLE_PATH", "consolePath");
  fromEnv("AGENTRY_TLS_CERT_FILE", "tlsCertFile");
  fromEnv("AGENTRY_TLS_KEY_FILE", "tlsKeyFile");
  try {
    if (env.length > 0)
      config.apply(env, "environment");
  } catch (Exception e) {
    logWarn("agentry: invalid environment configuration: %s", e.msg);
  }

  // 4. VCAP_SERVICES
  auto vcap = environment.get("VCAP_SERVICES", "");
  if (vcap.length > 0) {
    try {
      auto credentials = findServiceCredentials(parseJsonString(vcap), "agentry-config");
      if (credentials.type == Json.Type.object)
        config.apply(credentials, "VCAP_SERVICES");
      applyXsuaa(config, findServiceCredentials(parseJsonString(vcap), "xsuaa"));
    } catch (Exception e) {
      logWarn("agentry: cannot parse VCAP_SERVICES: %s", e.msg);
    }
  }

  return config;
}

/// An XSUAA binding always selects its tokens: a service on BTP must not
/// silently fall back to another login.
void applyXsuaa(ref AgentryConfig config, Json uaa) {
  if (uaa.type != Json.Type.object)
    return;
  config.authMode = "xsuaa";
  config.xsuaaVerificationKey = uaa.fieldString("verificationkey");
  config.xsuaaAppName = uaa.fieldString("xsappname");
  if (config.providerTenant.length == 0)
    config.providerTenant = uaa.fieldString("tenantid", uaa.fieldString("identityzoneid"));
}

/// Reject contradictory or unsafe settings before the server starts.
void validateConfig(const AgentryConfig c) {
  enforce(["jwt", "xsuaa", "open"].canFind(c.authMode), "authMode must be jwt, xsuaa or open");
  enforce(c.authMode != "xsuaa" || (c.xsuaaVerificationKey.length && c.xsuaaAppName.length),
    "authMode xsuaa needs an XSUAA binding with verificationkey and xsappname");
  enforce(c.jwtSecret.length == 0 || c.jwtSecret.length >= 32, "jwtSecret needs at least 32 characters");
  enforce(c.minPasswordLength >= 8, "minPasswordLength must be at least 8");
  enforce(c.maxFailedLogins >= 1 && c.lockMinutes >= 1, "maxFailedLogins and lockMinutes must be positive");
  enforce(c.maxFileMb >= 1 && c.maxFileMb <= 1024 && c.maxStorageMb >= 0, "maxFileMb must be 1 to 1024, maxStorageMb not negative");
  enforce((c.tlsCertFile.length > 0) == (c.tlsKeyFile.length > 0), "tlsCertFile and tlsKeyFile belong together");
  enforce(c.consolePath.length == 0 || (c.consolePath.length > 1 && c.consolePath[0] == '/' && c.consolePath[$ - 1] != '/'),
    "consolePath must look like /ui");
}

/// Find the credentials of a bound service by instance name, binding name or tag.
Json findServiceCredentials(Json vcapServices, string nameOrTag) {
  if (vcapServices.type != Json.Type.object)
    return Json.undefined;
  foreach (label, instances; vcapServices.get!(Json[string])) {
    if (instances.type != Json.Type.array)
      continue;
    foreach (instance; instances.get!(Json[])) {
      bool match = label == nameOrTag || instance.fieldString("name") == nameOrTag
        || instance.fieldString("binding_name") == nameOrTag
        || instance.fieldStrings("tags").canFind(nameOrTag);
      if (match && "credentials" in instance)
        return instance["credentials"];
    }
  }
  return Json.undefined;
}

private string locateConfigFile() {
  auto explicit = environment.get("AGENTRY_CONFIG_FILE", "");
  if (explicit.length > 0)
    return explicit.exists ? explicit : "";

  string[] candidates = [buildPath("config", "default.json"), buildPath("backend", "config", "default.json")];
  try {
    auto exeDir = (() @trusted => thisExePath.dirName)();
    candidates ~= buildPath(exeDir, "..", "config", "default.json");
    candidates ~= buildPath(exeDir, "config", "default.json");
  } catch (Exception) {
  }
  foreach (c; candidates)
    if (c.exists)
      return c;
  return "";
}
///
unittest {
  mixin(ShowTest!("AgentryConfig"));

  AgentryConfig cfg;
  cfg.apply(parseJsonString(`{"port": 9000, "storage": "memory", "watchdogTenants": "a, b"}`), "test");
  assert(cfg.port == 9000);
  assert(!cfg.usesFileStorage);
  assert(cfg.watchdogTenants == ["a", "b"]);

  auto vcap = parseJsonString(`{"user-provided": [{"name": "agentry-config", "credentials": {"port": "9100"}}]}`);
  cfg.apply(findServiceCredentials(vcap, "agentry-config"), "vcap");
  assert(cfg.port == 9100);
  assert(cfg.sources == ["defaults", "test", "vcap"]);

  AgentryConfig bound;
  applyXsuaa(bound, parseJsonString(`{"verificationkey": "k", "xsappname": "app!t1", "tenantid": "prov"}`));
  assert(bound.authMode == "xsuaa" && bound.provider == "prov");
  // found by the label of the service, whatever the instance is called
  assert(findServiceCredentials(parseJsonString(`{"xsuaa": [{"name": "x", "credentials": {"a": 1}}]}`), "xsuaa").type
      == Json.Type.object);
  validateConfig(bound);
  bound.jwtSecret = "top secret";
  assert(bound.toJson["jwtSecret"].get!string == "***");
  bound.authMode = "none";
  bool refused;
  try
    validateConfig(bound);
  catch (Exception)
    refused = true;
  assert(refused);
}
