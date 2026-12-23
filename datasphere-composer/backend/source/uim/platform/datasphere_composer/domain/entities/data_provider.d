/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A system that supplies data products (e.g. SAP S/4HANA Cloud). Only
/// active providers feed the composition; a provider with data products
/// cannot be deleted.
module uim.platform.datasphere_composer.domain.entities.data_provider;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

struct DataProvider {
  mixin TenantEntity!DataProviderId;

  string name;
  string description;
  ProviderStatus status = ProviderStatus.active;
  SystemType systemType = SystemType.s4hanaCloud;
  string connectionUrl;
  string region;

  bool isActive() const {
    return status == ProviderStatus.active;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireUrl(connectionUrl, "connectionUrl");
    requireMaxLength(region, 64, "region");
  }
}

///
unittest {
  DataProvider p;
  p.name = "S/4HANA Cloud";
  p.validate();
  assert(p.isActive);
  p.connectionUrl = "ftp://x";
  assert(failsWith(ComposerErrorKind.invalid, () { p.validate(); }));
}
