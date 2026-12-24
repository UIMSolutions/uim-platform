/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A zero-copy connector: links an account with an SAP Business Data Cloud (BDC)
/// tenant, so that data products are shared without copies.
module uim.platform.snowflake.domain.entities.zerocopy_connector;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

struct ZerocopyConnector {
  mixin TenantEntity!ZerocopyConnectorId;

  SnowflakeAccountId accountId;
  string name;
  string description;
  string invitationLink;
  string bdcTenantId;
  string metadata; /// JSON object as text
  ConnectorStatus status = ConnectorStatus.pending;
  long enrolledAt; /// (computed)

  bool isActive() const {
    return status == ConnectorStatus.active;
  }

  void validate() const {
    requireId(accountId.value, "accountId");
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireHttpUrl(invitationLink, "invitationLink");
    requireMaxLength(bdcTenantId, 200, "bdcTenantId");
    requireJson(metadata, JsonKind.object, "metadata");
  }
}

///
unittest {
  ZerocopyConnector c;
  c.name = "BDC";
  assert(failsWith(SnowflakeErrorKind.invalid, () { c.validate(); }), "the account is required");
  c.accountId = SnowflakeAccountId("analytics");
  c.validate();
  assert(!c.isActive);
}
