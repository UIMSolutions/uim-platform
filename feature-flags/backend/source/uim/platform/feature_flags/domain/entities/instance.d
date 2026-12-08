/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A service instance: the namespace of the flags of one application (or
/// landscape) — applications bound to the instance evaluate its flags.
/// FeatureFlag names are unique per instance, so "new-checkout" can be on in
/// "web-shop-dev" and off in "web-shop-prod".
module uim.platform.feature_flags.domain.entities.instance;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

struct Instance {
  mixin TenantEntity!InstanceId;

  string name; /// unique per tenant
  string description;
  InstanceEnvironment environment = InstanceEnvironment.development;
  string[] labels;

  void validate() const {
    requireId(id.value, "instanceId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    requireLabels(labels);
  }
}

///
unittest {
  Instance i;
  i.id = InstanceId("web-shop");
  assert(failsWith(FflErrorKind.invalid, () { i.validate(); }), "name required");
  i.name = "Web shop";
  i.validate();
  i.id = InstanceId("web shop");
  assert(failsWith(FflErrorKind.invalid, () { i.validate(); }), "invalid id");
}
