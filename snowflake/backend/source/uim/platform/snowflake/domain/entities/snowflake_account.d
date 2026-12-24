/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A Snowflake account provisioned for the tenant: region, first administrator
/// and the URLs of the activation. Only active accounts run warehouses, enroll
/// connectors and share data products.
module uim.platform.snowflake.domain.entities.snowflake_account;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

struct SnowflakeAccount {
  mixin TenantEntity!SnowflakeAccountId;

  string name;
  string region; /// e.g. "eu-central-1"
  string adminEmail;
  string adminFirstName;
  string adminLastName;
  string organizationUrl;
  string activationUrl;
  string entitlementSystemId;
  string metadata; /// JSON object as text
  AccountStatus status = AccountStatus.pending;
  long activatedAt; /// first activation (computed)

  bool isActive() const {
    return status == AccountStatus.active;
  }

  void validate() const {
    requireName(name);
    requireText(region, "region");
    requireMaxLength(region, 100, "region");
    requireEmail(adminEmail, "adminEmail");
    requireMaxLength(adminFirstName, 100, "adminFirstName");
    requireMaxLength(adminLastName, 100, "adminLastName");
    requireHttpUrl(organizationUrl, "organizationUrl");
    requireHttpUrl(activationUrl, "activationUrl");
    requireMaxLength(entitlementSystemId, 200, "entitlementSystemId");
    requireJson(metadata, JsonKind.object, "metadata");
  }
}

///
unittest {
  SnowflakeAccount a;
  a.name = "Analytics";
  assert(failsWith(SnowflakeErrorKind.invalid, () { a.validate(); }), "the region is required");
  a.region = "eu-central-1";
  a.organizationUrl = "https://acme.snowflakecomputing.com";
  a.validate();
  a.activationUrl = "javascript:alert(1)";
  assert(failsWith(SnowflakeErrorKind.invalid, () { a.validate(); }), "links are http(s) URLs");
}
