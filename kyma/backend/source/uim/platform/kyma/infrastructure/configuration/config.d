/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.kyma.infrastructure.configuration.config;

import std.file : exists, readText, thisExePath;
import std.exception : enforce;
import std.path : buildPath, dirName;
import std.process : environment;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// Type-safe service configuration.
///
/// Precedence (lowest → highest):
///   1. compiled defaults (this struct)
///   2. config file  (KYMA_CONFIG_FILE or config/default.json)
///   3. environment variables (KYMA_*, PORT)
///   4. VCAP_SERVICES — credentials of a bound service named/tagged "kyma-config"
enum AuthMode {
  jwt, /// built-in login
  xsuaa, /// SAP BTP (selected by an XSUAA binding in VCAP_SERVICES)
  open, /// no authentication, local development only
}

struct KymaConfig {
  string serviceName = "Kyma Runtime Service";
  string host = "0.0.0.0";
  /// HTTP on `port`, HTTPS on `httpsPort`: each can be switched off.
  bool httpEnabled = true;
  ushort port = 8095;
  bool httpsEnabled;
  ushort httpsPort = 8443;
  string tlsCertFile; /// certificate chain (PEM)
  string tlsKeyFile; /// private key (PEM)
  string logLevel = "info";
  /// "memory" (volatile) or "file" (JSON snapshots in dataDir, shared by server/CLI/GUI)
  string storage = "file";
  string dataDir = "data";
  string defaultTenant = "default";
  string odataPath = "/odata/v4/kyma";
  /// Run the reconciler every N seconds in the server (0 = off).
  int reconcileIntervalSeconds = 10;
  /// Limit the reconciler to these tenants (empty = all active tenants).
  string[] reconcileTenants;
  /// Serve the Fiori app from this directory at "/" (local development; "" = off).
  string frontendDir = "../frontend";
  /// The web console (tabler.io, htmx) at this path ("" = off).
  string consolePath = "/ui";

  // ── file storage ──────────────────────────────────────────────────────
  /// Directory of the contents ("" = <dataDir>/files).
  string fileDir;
  int maxFileMb = 32;
  int maxStorageMb = 1024; /// per tenant, 0 = unlimited

  // ── authentication ────────────────────────────────────────────────────
  AuthMode authMode = AuthMode.jwt;
  /// Signs the sessions (at least 32 characters). Empty = random per process.
  string jwtSecret;
  int sessionTtlMinutes = 480;
  /// First administrator of the provider tenant (= defaultTenant).
  string adminUser = "admin";
  /// Empty = generate one and log it once.
  string adminPassword;
  uint passwordIterations = 600_000;
  AccessPolicy accessPolicy;
  string xsuaaVerificationKey;
  string xsuaaAppName;
  /// Host part after a subscriber's subdomain, e.g. "-kyma.cfapps.eu10.hana.ondemand.com".
  string subscriberUrlSuffix;

  /// Where the values came from (for diagnostics).
  string[] sources = ["defaults"];

  /// Apply a flat JSON object of settings (strings are coerced).
  void apply(Json values, string source) {
    if (values.type != Json.Type.object)
      return;
    if (auto v = "serviceName" in values) serviceName = jsonText(*v);
    if (auto v = "host" in values) host = jsonText(*v);
    if (auto v = "port" in values) port = toPort(*v, "port");
    if (auto v = "httpEnabled" in values) httpEnabled = toSwitch(*v, "httpEnabled");
    if (auto v = "httpsEnabled" in values) httpsEnabled = toSwitch(*v, "httpsEnabled");
    if (auto v = "httpsPort" in values) httpsPort = toPort(*v, "httpsPort");
    if (auto v = "tlsCertFile" in values) tlsCertFile = jsonText(*v);
    if (auto v = "tlsKeyFile" in values) tlsKeyFile = jsonText(*v);
    if (auto v = "consolePath" in values) {
      consolePath = jsonText(*v);
      enforce(consolePath.length == 0 || (consolePath.length > 1 && consolePath[0] == '/' && consolePath[$ - 1] != '/'),
        "consolePath must look like /ui");
    }
    if (auto v = "fileDir" in values) fileDir = jsonText(*v);
    if (auto v = "maxFileMb" in values) {
      maxFileMb = cast(int) jsonLong(*v, maxFileMb);
      enforce(maxFileMb >= 1 && maxFileMb <= 1024, "maxFileMb must be 1 to 1024");
    }
    if (auto v = "maxStorageMb" in values) {
      maxStorageMb = cast(int) jsonLong(*v, maxStorageMb);
      enforce(maxStorageMb >= 0, "maxStorageMb must not be negative");
    }
    if (auto v = "logLevel" in values) logLevel = jsonText(*v);
    if (auto v = "storage" in values) storage = jsonText(*v);
    if (auto v = "dataDir" in values) dataDir = jsonText(*v);
    if (auto v = "defaultTenant" in values) defaultTenant = jsonText(*v);
    if (auto v = "odataPath" in values) odataPath = jsonText(*v);
    if (auto v = "frontendDir" in values) frontendDir = jsonText(*v);
    if (auto v = "reconcileIntervalSeconds" in values)
      reconcileIntervalSeconds = cast(int) jsonLong(*v, reconcileIntervalSeconds);
    if (auto v = "reconcileTenants" in values)
      reconcileTenants = jsonStrings(*v);
    if (auto v = "authMode" in values) {
      if (!isEnumText!AuthMode(jsonText(*v))) // never fall back to another mode silently
        throw new Exception("unknown authMode '" ~ jsonText(*v) ~ "' (jwt, xsuaa, open)");
      authMode = parseEnum!AuthMode(jsonText(*v), authMode);
    }
    if (auto v = "jwtSecret" in values) jwtSecret = jsonText(*v);
    if (auto v = "sessionTtlMinutes" in values) sessionTtlMinutes = cast(int) jsonLong(*v, sessionTtlMinutes);
    if (auto v = "adminUser" in values) adminUser = jsonText(*v);
    if (auto v = "adminPassword" in values) adminPassword = jsonText(*v);
    if (auto v = "passwordIterations" in values) passwordIterations = cast(uint) jsonLong(*v, passwordIterations);
    if (auto v = "minPasswordLength" in values)
      accessPolicy.minPasswordLength = cast(size_t) jsonLong(*v, accessPolicy.minPasswordLength);
    if (auto v = "maxFailedLogins" in values)
      accessPolicy.maxFailedLogins = cast(int) jsonLong(*v, accessPolicy.maxFailedLogins);
    if (auto v = "lockMinutes" in values) accessPolicy.lockMinutes = cast(int) jsonLong(*v, accessPolicy.lockMinutes);
    if (auto v = "subscriberUrlSuffix" in values) subscriberUrlSuffix = jsonText(*v);
    sources ~= source;
  }

  /// A switch must be readable: a typo in "httpEnabled": "flase" must not leave HTTP on.
  private static bool toSwitch(Json v, string key) {
    enforce(jsonBool(v, false) == jsonBool(v, true), key ~ " must be true or false");
    return jsonBool(v);
  }

  private static ushort toPort(Json v, string key) {
    auto number = jsonLong(v, -1);
    enforce(number >= 0 && number <= ushort.max, key ~ " must be a port number");
    return cast(ushort) number;
  }

  string fileStorageDir() const {
    return fileDir.length > 0 ? fileDir : buildPath(dataDir, "files");
  }

  FileLimits fileLimits() const {
    return FileLimits(maxFileMb * 1024L * 1024, maxStorageMb * 1024L * 1024);
  }

  bool usesFileStorage() const {
    return storage == "file";
  }

  /// Everything except secrets.
  Json toJson() const {
    auto tenants = Json.emptyArray;
    foreach (t; reconcileTenants)
      tenants ~= Json(t);
    auto origins = Json.emptyArray;
    foreach (s; sources)
      origins ~= Json(s);
    return Json.emptyObject
      .set("serviceName", serviceName)
      .set("host", host)
      .set("httpEnabled", httpEnabled)
      .set("port", port)
      .set("httpsEnabled", httpsEnabled)
      .set("httpsPort", httpsPort)
      .set("tlsCertFile", tlsCertFile)
      .set("tlsKeyFile", tlsKeyFile)
      .set("consolePath", consolePath)
      .set("fileDir", fileStorageDir)
      .set("maxFileMb", maxFileMb)
      .set("maxStorageMb", maxStorageMb)
      .set("logLevel", logLevel)
      .set("storage", storage)
      .set("dataDir", dataDir)
      .set("defaultTenant", defaultTenant)
      .set("odataPath", odataPath)
      .set("reconcileIntervalSeconds", reconcileIntervalSeconds)
      .set("reconcileTenants", tenants)
      .set("frontendDir", frontendDir)
      .set("authMode", enumText(authMode))
      .set("sessionTtlMinutes", sessionTtlMinutes)
      .set("adminUser", adminUser)
      .set("minPasswordLength", accessPolicy.minPasswordLength)
      .set("maxFailedLogins", accessPolicy.maxFailedLogins)
      .set("lockMinutes", accessPolicy.lockMinutes)
      .set("sources", origins);
  }
}

/// Load configuration with the documented precedence. Throws if the config file
/// or an environment variable is invalid: falling back to defaults could, for
/// example, open a listener that was switched off.
KymaConfig loadConfig() {
  KymaConfig config;

  // 2. config file
  auto file = locateConfigFile();
  if (file.length > 0) {
    try {
      config.apply(parseJsonString((() @trusted => readText(file))()), file);
    } catch (Exception e) {
      throw new Exception("Invalid configuration file " ~ file ~ ": " ~ e.msg);
    }
  }

  // 3. environment variables
  auto env = Json.emptyObject;
  void fromEnv(string variable, string key) {
    auto value = environment.get(variable, "");
    if (value.length > 0)
      env[key] = value;
  }
  // features that an empty value switches off
  void fromEnvOrOff(string variable, string key) {
    auto value = environment.get(variable, null);
    if (value !is null)
      env[key] = value;
  }
  fromEnv("KYMA_SERVICE_NAME", "serviceName");
  fromEnv("KYMA_HOST", "host");
  fromEnv("KYMA_PORT", "port");
  fromEnv("PORT", "port"); // Cloud Foundry
  fromEnv("KYMA_HTTP_ENABLED", "httpEnabled");
  fromEnv("KYMA_HTTPS_ENABLED", "httpsEnabled");
  fromEnv("KYMA_HTTPS_PORT", "httpsPort");
  fromEnv("KYMA_TLS_CERT_FILE", "tlsCertFile");
  fromEnv("KYMA_TLS_KEY_FILE", "tlsKeyFile");
  fromEnvOrOff("KYMA_CONSOLE_PATH", "consolePath");
  fromEnv("KYMA_FILE_DIR", "fileDir");
  fromEnv("KYMA_MAX_FILE_MB", "maxFileMb");
  fromEnv("KYMA_MAX_STORAGE_MB", "maxStorageMb");
  fromEnv("KYMA_LOG_LEVEL", "logLevel");
  fromEnv("KYMA_STORAGE", "storage");
  fromEnv("KYMA_DATA_DIR", "dataDir");
  fromEnv("KYMA_DEFAULT_TENANT", "defaultTenant");
  fromEnv("KYMA_ODATA_PATH", "odataPath");
  fromEnv("KYMA_RECONCILE_INTERVAL", "reconcileIntervalSeconds");
  fromEnv("KYMA_RECONCILE_TENANTS", "reconcileTenants");
  fromEnvOrOff("KYMA_FRONTEND_DIR", "frontendDir");
  fromEnv("KYMA_AUTH_MODE", "authMode");
  fromEnv("KYMA_JWT_SECRET", "jwtSecret");
  fromEnv("KYMA_SESSION_TTL_MINUTES", "sessionTtlMinutes");
  fromEnv("KYMA_ADMIN_USER", "adminUser");
  fromEnv("KYMA_ADMIN_PASSWORD", "adminPassword");
  fromEnv("KYMA_PASSWORD_ITERATIONS", "passwordIterations");
  fromEnv("KYMA_MIN_PASSWORD_LENGTH", "minPasswordLength");
  fromEnv("KYMA_MAX_FAILED_LOGINS", "maxFailedLogins");
  fromEnv("KYMA_LOCK_MINUTES", "lockMinutes");
  fromEnv("KYMA_SUBSCRIBER_URL_SUFFIX", "subscriberUrlSuffix");
  try {
    if (env.length > 0)
      config.apply(env, "environment");
  } catch (Exception e) {
    throw new Exception("Invalid environment variables: " ~ e.msg);
  }

  // 4. VCAP_SERVICES
  auto vcap = environment.get("VCAP_SERVICES", "");
  if (vcap.length > 0) {
    try {
      auto credentials = findServiceCredentials(parseJsonString(vcap), "kyma-config");
      if (credentials.type == Json.Type.object)
        config.apply(credentials, "VCAP_SERVICES");
      // a bound XSUAA instance always wins over the built-in login
      auto uaa = findServiceCredentials(parseJsonString(vcap), "xsuaa");
      if (uaa.type == Json.Type.object) {
        config.authMode = AuthMode.xsuaa;
        config.xsuaaVerificationKey = fieldString(uaa, "verificationkey");
        config.xsuaaAppName = fieldString(uaa, "xsappname");
      }
    } catch (Exception e) {
      logWarn("kyma: cannot parse VCAP_SERVICES: %s", e.msg);
    }
  }

  return config;
}

/// Find the credentials of a bound service by service, instance or binding name or tag.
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
  auto explicit = environment.get("KYMA_CONFIG_FILE", "");
  if (explicit.length > 0)
    return explicit.exists ? explicit : "";

  string[] candidates = [buildPath("config", "default.json"), buildPath("backend", "config", "default.json")];
  try {
    auto exeDir = (() @trusted => thisExePath.dirName)();
    candidates ~= buildPath(exeDir, "..", "config", "default.json");
  } catch (Exception) {
  }
  foreach (c; candidates)
    if (c.exists)
      return c;
  return "";
}

///
unittest {
  mixin(ShowTest!("KymaConfig"));

  KymaConfig cfg;
  cfg.apply(parseJsonString(`{"port": 9000, "storage": "memory", "reconcileTenants": "a, b"}`), "test");
  assert(cfg.port == 9000);
  assert(!cfg.usesFileStorage);
  assert(cfg.reconcileTenants == ["a", "b"]);

  // secrets are not shown, wrong modes are refused
  cfg.apply(parseJsonString(`{"jwtSecret": "s3cret", "adminPassword": "pa55", "authMode": "open"}`), "test");
  assert(cfg.authMode == AuthMode.open);
  assert(!cfg.toJson.toString.canFind("s3cret") && !cfg.toJson.toString.canFind("pa55"));
  bool refused;
  try
    cfg.apply(parseJsonString(`{"authMode": "none"}`), "test");
  catch (Exception)
    refused = true;
  assert(refused);

  foreach (bad; [`{"httpEnabled": "flase"}`, `{"port": 70000}`, `{"consolePath": "ui"}`, `{"maxFileMb": 0}`]) {
    refused = false;
    try
      cfg.apply(parseJsonString(bad), "test");
    catch (Exception)
      refused = true;
    assert(refused, bad);
  }
  cfg.apply(parseJsonString(`{"httpEnabled": "off", "httpsEnabled": true, "httpsPort": "9443"}`), "test");
  assert(!cfg.httpEnabled && cfg.httpsEnabled && cfg.httpsPort == 9443);

  auto vcap = parseJsonString(`{"user-provided": [{"name": "kyma-config", "credentials": {"port": "9100"}}]}`);
  cfg.apply(findServiceCredentials(vcap, "kyma-config"), "vcap");
  assert(cfg.port == 9100);
}
