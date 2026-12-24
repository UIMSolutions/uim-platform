/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A request for a new Snowflake account. The account management processes it;
/// completing it links (or creates) the account.
module uim.platform.snowflake.domain.entities.provisioning_request;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

struct ProvisioningRequest {
  mixin TenantEntity!ProvisioningRequestId;

  string accountName;
  string region;
  string adminEmail;
  string adminFirstName;
  string adminLastName;
  string metadata; /// JSON object as text
  // state (computed)
  string requestedBy;
  ProvisioningStatus status = ProvisioningStatus.pending;
  SnowflakeAccountId resultAccountId;
  string errorMessage;
  long completedAt; /// completed, failed or cancelled at

  void validate() const {
    requireName(accountName, "accountName");
    requireText(region, "region");
    requireMaxLength(region, 100, "region");
    requireText(adminEmail, "adminEmail");
    requireEmail(adminEmail, "adminEmail");
    requireName(adminFirstName, "adminFirstName");
    requireName(adminLastName, "adminLastName");
    requireMaxLength(errorMessage, 1000, "errorMessage");
    requireJson(metadata, JsonKind.object, "metadata");
  }
}

///
unittest {
  ProvisioningRequest r;
  r.accountName = "Analytics";
  r.region = "eu-central-1";
  r.adminEmail = "ada@example.com";
  r.adminFirstName = "Ada";
  assert(failsWith(SnowflakeErrorKind.invalid, () { r.validate(); }), "the last name is required");
  r.adminLastName = "Lovelace";
  r.validate();
}
