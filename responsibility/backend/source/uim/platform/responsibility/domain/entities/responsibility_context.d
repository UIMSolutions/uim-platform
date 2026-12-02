/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A responsibility context: a type of business object or process for which
/// agents are determined ("Purchase order approval" for
/// sap.mm.PurchaseOrder). The object type is unique in the tenant, so
/// callers may determine by object type instead of context id.
module uim.platform.responsibility.domain.entities.responsibility_context;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct ResponsibilityContext {
  mixin TenantEntity!ResponsibilityContextId;

  string name;
  string description;
  string objectType; /// technical type of the business object
  string namespace_; /// e.g. "com.sap.procurement"
  ContextStatus status = ContextStatus.active;

  bool isActive() const {
    return status == ContextStatus.active;
  }

  void validate() const {
    requireId(id.value, "contextId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    requireMaxLength(description, 2000, "description");
    requireObjectType(objectType);
    requireOptionalNamespace(namespace_);
  }
}

///
unittest {
  ResponsibilityContext c;
  c.id = ResponsibilityContextId("po-approval");
  c.name = "Purchase order approval";
  assert(failsWith(RspErrorKind.invalid, () { c.validate(); }), "object type required");
  c.objectType = "sap.mm.PurchaseOrder";
  c.namespace_ = "com.sap.procurement";
  c.validate();
}
