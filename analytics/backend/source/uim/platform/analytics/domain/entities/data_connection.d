/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A data connection: how the analytics reach a source system (SAP
/// Datasphere, SAP HANA, SAP S/4HANA, SAP BW, OData, SQL) or uploaded files.
/// Assets are built on a connection; a connection that assets still use
/// cannot be deleted. Secrets are never stored here: the technical user
/// names a credential of the credential store of the platform.
module uim.platform.analytics.domain.entities.data_connection;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

struct DataConnection {
  mixin TenantEntity!ConnectionId;

  string name;
  string description;
  ConnectionType connectionType = ConnectionType.datasphere;
  ConnectionMode mode = ConnectionMode.live;
  ConnectionStatus status = ConnectionStatus.active;
  AuthenticationType authentication = AuthenticationType.sso;
  string sourceSystem; /// system id ("sap-datasphere-eu10")
  string url; /// address of the source system (remote types)
  string technicalUser; /// user name of the credential (basic, oauth2)
  string defaultSchema; /// space, schema or catalog
  long lastCheckedAt; /// std time of the last connection check
  string lastError; /// message of the last failed check (stored message)

  /// Assets may be published on it.
  bool usable() const {
    return status == ConnectionStatus.active;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireText(sourceSystem, "sourceSystem");
    requireMaxLength(sourceSystem, 100, "sourceSystem");
    requireMaxLength(technicalUser, 200, "technicalUser");
    requireMaxLength(defaultSchema, 200, "defaultSchema");
    if (isJdbcUrl(url))
      requireMaxLength(url, 500, "url");
    else
      requireAddress(url, ["http", "https", "hdb"], "url");
    if (isRemote(connectionType) && url.strip.length == 0)
      throw AnalyticsException.invalid("error.required", "@field.url");
    if (connectionType == ConnectionType.file && mode == ConnectionMode.live)
      throw AnalyticsException.ruleViolation("rule.fileLive", name);
    if ((authentication == AuthenticationType.basic || authentication == AuthenticationType.oauth2)
      && technicalUser.strip.length == 0)
      throw AnalyticsException.invalid("error.required", "@field.technicalUser");
  }
}

/// "jdbc:<subprotocol>:<rest>" (subprotocol: letters and digits; no blanks).
bool isJdbcUrl(string url) pure {
  auto u = url.strip;
  if (!u.toLower.startsWith("jdbc:"))
    return false;
  auto rest = u[5 .. $];
  auto colon = rest.indexOf(':');
  if (colon <= 0 || colon == cast(ptrdiff_t) rest.length - 1)
    return false;
  foreach (c; rest[0 .. colon])
    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')))
      return false;
  return !u.any!(c => c <= ' ');
}

///
unittest {
  assert(isJdbcUrl("jdbc:postgresql://dwh/x") && isJdbcUrl("jdbc:oracle:thin:@db:1521:X"));
  assert(!isJdbcUrl("jdbc:") && !isJdbcUrl("jdbc:pg") && !isJdbcUrl("jdbc:p g://x") && !isJdbcUrl("https://x"));
  DataConnection c;
  c.name = "Datasphere EU";
  c.sourceSystem = "dsp-eu10";
  assert(failsWith(AnalyticsErrorKind.invalid, () { c.validate(); }), "remote types need an address");
  c.url = "https://dsp.example.com";
  c.validate();
  c.url = "javascript:alert(1)";
  assert(failsWith(AnalyticsErrorKind.invalid, () { c.validate(); }));
  c.connectionType = ConnectionType.file;
  c.url = "";
  assert(failsWith(AnalyticsErrorKind.ruleViolation, () { c.validate(); }), "files are imported");
  c.mode = ConnectionMode.import_;
  c.validate();
  c.authentication = AuthenticationType.basic;
  assert(failsWith(AnalyticsErrorKind.invalid, () { c.validate(); }));
}
