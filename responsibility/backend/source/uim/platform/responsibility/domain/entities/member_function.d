/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A member function: a named job function of team members ("Approver",
/// "Reviewer", "Buyer"). Rules and definitions can narrow the agents to
/// members with certain functions.
module uim.platform.responsibility.domain.entities.member_function;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct MemberFunction {
  mixin TenantEntity!MemberFunctionId;

  string name;
  string description;
  string code; /// short unique code ("APPR")
  FunctionStatus status = FunctionStatus.active;

  bool isActive() const {
    return status == FunctionStatus.active;
  }

  void validate() const {
    requireId(id.value, "functionId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    requireOptionalCode(code);
  }
}

///
unittest {
  MemberFunction f;
  f.id = MemberFunctionId("approver");
  f.name = "Approver";
  f.code = "APPR";
  f.validate();
  assert(f.isActive);
}
