/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A PostgreSQL extension of an instance (postgis, pgcrypto, …).
module uim.platform.postgres.domain.entities.database_extension;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

struct DatabaseExtension {
  mixin TenantEntity!DatabaseExtensionId;

  ServiceInstanceId instanceId;
  string extensionName;
  string extensionVersion;
  string schema_ = "public";
  ExtensionStatus status = ExtensionStatus.enabled;

  void validate() const {
    requireId(instanceId.value, "instanceId");
    requireText(extensionName, "extensionName");
    requireSqlName(extensionName.replace("-", "_"), "extensionName"); // "uuid-ossp"
    requireMaxLength(extensionVersion, 50, "extensionVersion");
    requireSqlName(schema_, "schema");
  }
}

///
unittest {
  DatabaseExtension x;
  x.instanceId = ServiceInstanceId("orders");
  x.extensionName = "uuid-ossp";
  x.validate();
  x.extensionName = "x'; --";
  assert(failsWith(PostgresErrorKind.invalid, () { x.validate(); }));
}
