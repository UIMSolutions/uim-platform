/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A connection of an application to a system. The credentials are write-only:
/// sealed at rest (ISecretCipher), never part of an answer, a build or the log.
module uim.platform.build_apps.domain.entities.data_connection;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

struct DataConnection {
  mixin TenantEntity!DataConnectionId;

  ApplicationId applicationId;
  string name;
  string description;
  ConnectionType connectionType = ConnectionType.restApi;
  ConnectionStatus status = ConnectionStatus.pending;
  AuthMethod authMethod = AuthMethod.none;
  string baseUrl;
  string basePath;
  string credentials; /// sealed ("" = none)
  string headers; /// JSON object (no secrets)
  string queryParams; /// JSON object
  string responseMapping; /// JSON object
  string destinationName; /// SAP BTP destination

  bool hasCredentials() const {
    return credentials.length > 0;
  }

  /// Reached through a destination of SAP BTP instead of an own address?
  bool usesDestination() const {
    return connectionType == ConnectionType.sapBtpDestination;
  }

  /// Does the method need stored credentials?
  bool needsCredentials() const {
    return !usesDestination && authMethod != AuthMethod.none && authMethod != AuthMethod.sapBtpAuth;
  }

  /// Is everything maintained that a call needs?
  bool isComplete() const {
    return (usesDestination ? destinationName.length > 0 : baseUrl.length > 0) && (!needsCredentials || hasCredentials);
  }

  void validate() const @trusted {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireUrl(baseUrl, "baseUrl");
    if (baseUrl.canFind('@'))
      throw BuildAppsException.invalid("error.urlCredentials");
    requireMaxLength(basePath, 500, "basePath");
    requireMaxLength(destinationName, 200, "destinationName");
    auto h = requireJson(headers, JsonKind.object, "headers");
    if (h.isObject)
      foreach (string key, value; h)
        if (["authorization", "proxy-authorization", "cookie", "x-api-key", "api-key", "apikey"].canFind(key.toLower))
          throw BuildAppsException.invalid("error.secretHeader", key);
    requireJson(queryParams, JsonKind.object, "queryParams");
    requireJson(responseMapping, JsonKind.object, "responseMapping");
  }
}

///
unittest {
  DataConnection c;
  c.name = "ERP";
  c.validate();
  assert(!c.isComplete);
  c.baseUrl = "https://erp.example.com";
  c.authMethod = AuthMethod.basicAuth;
  assert(!c.isComplete && c.needsCredentials);
  c.credentials = "enc:v1:x";
  assert(c.isComplete);
  c.headers = `{"Authorization":"Basic abc"}`;
  assert(failsWith(BuildAppsErrorKind.invalid, () { c.validate(); }), "secrets belong into the credentials");
  c.headers = `{"Accept":"application/json"}`;
  c.validate();
}
