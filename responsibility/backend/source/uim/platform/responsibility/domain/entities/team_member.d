/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A member of a team: a user (id of the identity provider) with a RACI
/// role, an optional member function and an optional validity period
/// (std time; 0 = open). Only members valid at the time of a determination
/// can be agents.
module uim.platform.responsibility.domain.entities.team_member;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct TeamMember {
  mixin TenantEntity!TeamMemberId;

  TeamId teamId;
  string userId; /// user of the identity provider (also an e-mail address)
  string displayName;
  string email;
  MemberFunctionId functionId; /// optional
  MemberRole role = MemberRole.responsible;
  long validFrom; /// 0 = since ever
  long validTo; /// 0 = open end (inclusive end of the last valid day)

  /// Valid at the time (std time).
  bool isValidAt(long at) const {
    return (validFrom == 0 || validFrom <= at) && (validTo == 0 || at <= validTo);
  }

  /// The validity ended before the time.
  bool isExpiredAt(long at) const {
    return validTo != 0 && validTo < at;
  }

  void validate() const {
    requireId(id.value, "memberId");
    requireId(teamId.value, "teamId");
    requireUserRef(userId);
    requireMaxLength(displayName, 256, "displayName");
    requireEmail(email);
    requireOptionalId(functionId.value, "functionId");
    requireValidity(validFrom, validTo);
  }
}

/// The end of a validity must not be before its start (0 = open).
void requireValidity(long from, long to) {
  if (from != 0 && to != 0 && to < from)
    throw RspException.ruleViolation("rule.validityRange", isoDateText(from), isoDateText(to));
}

///
unittest {
  TeamMember m;
  m.id = TeamMemberId("m1");
  m.teamId = TeamId("ap");
  assert(failsWith(RspErrorKind.invalid, () { m.validate(); }), "user required");
  m.userId = "ada@example.com";
  m.validate();
  assert(m.isValidAt(5) && !m.isExpiredAt(5));
  m.validFrom = 10;
  m.validTo = 20;
  assert(!m.isValidAt(5) && m.isValidAt(10) && m.isValidAt(20) && !m.isValidAt(21) && m.isExpiredAt(21));
  m.validTo = 5;
  assert(failsWith(RspErrorKind.ruleViolation, () { m.validate(); }));
}
