/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A catalog groups commands (like the catalogs of SAP Automation Pilot).
/// Built-in catalogs come with the demo content; their commands can be run
/// and copied, not changed. A catalog with commands cannot be deleted.
module uim.platform.automation_pilot.domain.entities.catalog;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

struct Catalog {
  mixin TenantEntity!CatalogId;

  string name;
  string description;
  string version_ = "1.0.0";
  string[] labels;
  bool builtIn;

  void validate() const {
    requireId(id.value, "catalogId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireSemVer(version_);
    requireLabels(labels);
  }
}

///
unittest {
  Catalog c;
  c.id = CatalogId("cf-operations");
  c.name = "Cloud Foundry operations";
  c.validate();
  c.version_ = "1";
  assert(failsWith(AplErrorKind.invalid, () { c.validate(); }));
}
