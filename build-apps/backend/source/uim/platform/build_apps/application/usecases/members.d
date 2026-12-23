/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The members of a project (IManageMembers).
module uim.platform.build_apps.application.usecases.members;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

class ManageMembersUseCase : ResourceInteractor!(ProjectMember, ProjectMemberId, MemberInput), IManageMembers {
  this(BuildAppsRepositories repos, IClock clock, IAuditTrail audit, IBuildAppsUnitOfWork unitOfWork, BuildAppsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IBuildAppsRepository!(ProjectMember, ProjectMemberId) store() {
    return repos.members;
  }

  protected override string term() {
    return "member";
  }

  protected override string eventPrefix() {
    return "member";
  }

  protected override string writeScope() {
    return designScope;
  }

  protected override string[] immutableAttributes() {
    return ["applicationId", "userId"];
  }

  protected override MemberInput toInput(const ProjectMember e) {
    return inputOf!MemberInput(e);
  }

  protected override Json auditData(const ProjectMember e) {
    return Json(["name": Json(e.userId.value), "applicationId": Json(e.applicationId.value),
      "role": Json(cast(string) e.role)]);
  }

  protected override void authorizeWrite(TenantId t, const ProjectMember e, const Caller caller) {
    caller.require(designScope);
    requireProjectRole(t, applicationOf(t, e.applicationId.value), caller, ownerRoles);
  }

  protected override void fromInput(TenantId t, ref ProjectMember e, MemberInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    auto account = repos.users.findById(t, UserAccountId(e.userId.value));
    if (e.displayName.length == 0)
      e.displayName = account.displayName;
    if (e.email.length == 0)
      e.email = account.email;
    if (e.status == MemberStatus.invited && e.invitedAt == 0)
      e.invitedAt = now;
    if (e.isActive && e.joinedAt == 0)
      e.joinedAt = now;
  }

  protected override void beforeSave(TenantId t, ref ProjectMember e, bool creating, const string[] changed,
    const Caller caller) {
    auto members = repos.members.findByReference(t, "applicationId", e.applicationId.value);
    if (members.any!(m => m.id != e.id && m.userId == e.userId))
      throw BuildAppsException.conflict("rule.memberExists", e.userId.value);
    if (!e.isOwner)
      requireOtherOwner(members, e);
  }

  protected override Json beforeRemove(TenantId t, const ProjectMember e, const Caller caller) {
    requireOtherOwner(repos.members.findByReference(t, "applicationId", e.applicationId.value), e);
    return Json.emptyObject;
  }

  /// If the stored member is an owner, another one must remain.
  private void requireOtherOwner(const ProjectMember[] members, const ProjectMember e) {
    if (members.any!(m => m.id == e.id && m.isOwner) && !members.any!(m => m.id != e.id && m.isOwner))
      throw BuildAppsException.ruleViolation("rule.lastOwner");
  }
}
