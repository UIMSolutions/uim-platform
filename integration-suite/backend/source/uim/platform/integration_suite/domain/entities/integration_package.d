/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An integration package: the unit in which integration content (flows
/// and message mappings) is developed, versioned and shipped. Deprecated
/// packages keep their content, but their flows cannot be deployed.
module uim.platform.integration_suite.domain.entities.integration_package;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct IntegrationPackage {
  mixin TenantEntity!IntegrationPackageId;

  string name;
  string shortText;
  string description;
  string version_ = "1.0.0";
  string vendor;
  string category; /// e.g. "Sales", "Finance", "B2B"
  string[] tags;
  PackageStatus status = PackageStatus.draft;

  void validate() const {
    requireId(id.value, "packageId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(shortText, 200, "shortText");
    requireMaxLength(description, 4000, "description");
    requireMaxLength(vendor, 100, "vendor");
    requireMaxLength(category, 100, "category");
    normalizeVersion(version_);
    requireLabels(tags);
  }
}

///
unittest {
  IntegrationPackage p;
  p.id = IntegrationPackageId("order-to-cash");
  assert(failsWith(IsuErrorKind.invalid, () { p.validate(); }), "name");
  p.name = "Order to Cash";
  p.validate();
  p.version_ = "one";
  assert(failsWith(IsuErrorKind.invalid, () { p.validate(); }));
}
