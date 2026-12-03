/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The organization (Maintain): team categories, team types, teams (with
/// their hierarchy and status), team members and member functions.
///
/// Codes are unique per tenant. A team's category follows its type. The
/// hierarchy has no cycles. Deleting a team deletes its members; objects
/// that are still referenced (types of a category, teams of a type, teams
/// used by rules or definitions, sub-teams, functions in use) cannot be
/// deleted.
module uim.platform.responsibility.application.usecases.organization;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

class ManageCategoriesUseCase : ResourceInteractor!(TeamCategory, TeamCategoryId, CategoryInput), IManageCategories {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRspRepository!(TeamCategory, TeamCategoryId) store() {
    return repos.categories;
  }

  protected override string term() {
    return "category";
  }

  protected override string eventPrefix() {
    return "category";
  }

  protected override string writeScope() {
    return maintainScope;
  }

  protected override CategoryInput toInput(const TeamCategory e) {
    return CategoryInput(e.name, e.description, e.code);
  }

  protected override void fromInput(TenantId t, ref TeamCategory e, CategoryInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.code = i.code.strip.toUpper;
  }

  protected override void beforeSave(TenantId t, ref TeamCategory e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueCode(repos.categories.findAll(t), e, "category");
  }

  protected override Json beforeRemove(TenantId t, const TeamCategory e, const Caller caller) {
    auto used = repos.teamTypes.countByReference(t, "categoryId", e.id.value) + repos.teams.countByReference(t,
      "categoryId", e.id.value);
    if (used > 0)
      throw RspException.ruleViolation("rule.categoryInUse", e.id.value, used.to!string);
    return Json.emptyObject;
  }
}

class ManageTeamTypesUseCase : ResourceInteractor!(TeamType, TeamTypeId, TeamTypeInput), IManageTeamTypes {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRspRepository!(TeamType, TeamTypeId) store() {
    return repos.teamTypes;
  }

  protected override string term() {
    return "teamType";
  }

  protected override string eventPrefix() {
    return "teamType";
  }

  protected override string writeScope() {
    return maintainScope;
  }

  protected override TeamTypeInput toInput(const TeamType e) {
    return TeamTypeInput(e.name, e.description, e.code, e.categoryId.value);
  }

  protected override void fromInput(TenantId t, ref TeamType e, TeamTypeInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.code = i.code.strip.toUpper;
    if (i.categoryId.strip.length == 0)
      throw RspException.invalid("error.required", "@field.categoryId");
    e.categoryId = categoryOf(t, i.categoryId).id;
  }

  protected override void beforeSave(TenantId t, ref TeamType e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueCode(repos.teamTypes.findAll(t), e, "teamType");
    if (creating || !changed.canFind("categoryId"))
      return;
    // the teams of the type follow its category
    auto category = e.categoryId;
    auto at = now;
    batch(() {
      foreach (team; repos.teams.findByReference(t, "teamTypeId", e.id.value)) {
        team.categoryId = category;
        stampUpdated(team, caller.user, at);
        repos.teams.save(team);
      }
    });
  }

  protected override Json beforeRemove(TenantId t, const TeamType e, const Caller caller) {
    auto teams = repos.teams.countByReference(t, "teamTypeId", e.id.value);
    if (teams > 0)
      throw RspException.ruleViolation("rule.teamTypeInUse", e.id.value, teams.to!string);
    return Json.emptyObject;
  }
}

class ManageTeamsUseCase : ResourceInteractor!(Team, TeamId, TeamInput), IManageTeams {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRspRepository!(Team, TeamId) store() {
    return repos.teams;
  }

  protected override string term() {
    return "team";
  }

  protected override string eventPrefix() {
    return "team";
  }

  protected override string writeScope() {
    return maintainScope;
  }

  protected override string[] immutableAttributes() {
    return ["status"];
  }

  protected override TeamInput toInput(const Team e) {
    return TeamInput(e.name, e.description, e.teamTypeId.value, e.categoryId.value, e.parentTeamId.value,
      cast(string) e.status, cast(string) e.scope_, e.scopeValue, e.email);
  }

  protected override void fromInput(TenantId t, ref Team e, TeamInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    if (i.teamTypeId.strip.length) {
      auto type = teamTypeOf(t, i.teamTypeId);
      e.teamTypeId = type.id;
      e.categoryId = type.categoryId;
    } else {
      e.teamTypeId = TeamTypeId.init;
      e.categoryId = i.categoryId.strip.length ? categoryOf(t, i.categoryId).id : TeamCategoryId.init;
    }
    e.parentTeamId = i.parentTeamId.strip.length ? teamOf(t, i.parentTeamId).id : TeamId.init;
    if (creating)
      e.status = parseDomainEnumOr!TeamStatus(i.status, TeamStatus.active, "status");
    e.scope_ = parseDomainEnumOr!AssignmentScope(i.scope_, AssignmentScope.global_, "scope");
    e.scopeValue = e.scope_ == AssignmentScope.global_ ? "" : i.scopeValue.strip;
    e.email = i.email.strip;
  }

  protected override void beforeSave(TenantId t, ref Team e, bool creating, const string[] changed, const Caller caller) {
    if (creating || !changed.canFind("parentTeamId"))
      return;
    TeamId parentOf(TeamId id) {
      return id == e.id ? e.parentTeamId : repos.teams.findById(t, id).parentTeamId;
    }

    if (wouldCycle(e.id, e.parentTeamId, &parentOf))
      throw RspException.ruleViolation("rule.teamCycle", e.id.value, e.parentTeamId.value);
  }

  protected override Json beforeRemove(TenantId t, const Team e, const Caller caller) {
    auto id = e.id.value;
    auto children = repos.teams.countByReference(t, "parentTeamId", id);
    if (children > 0)
      throw RspException.ruleViolation("rule.teamHasChildren", id, children.to!string);
    auto used = repos.rules.countByReference(t, "teamId", id) + repos.definitions.countByReference(t, "teamId", id);
    if (used > 0)
      throw RspException.ruleViolation("rule.teamInUse", id, used.to!string);
    auto members = repos.members.removeByReference(t, "teamId", id);
    return Json(["members": Json(members)]);
  }

  Team setStatus(TenantId t, TeamId id, string status, const Caller caller) {
    caller.require(maintainScope);
    auto e = get(t, id, caller);
    auto to = parseDomainEnum!TeamStatus(status, "status");
    if (e.status == to)
      return e;
    if (e.status == TeamStatus.archived)
      throw RspException.ruleViolation("rule.teamArchived", id.value);
    auto from = e.status;
    e.status = to;
    stampUpdated(e, caller.user, now);
    repos.teams.save(e);
    emit("team." ~ (to == TeamStatus.active ? "activated" : to == TeamStatus.inactive ? "deactivated" : "archived"), t,
      caller.user, id.value, Json(["from": Json(cast(string) from), "to": Json(cast(string) to)]));
    return e;
  }
}

class ManageMembersUseCase : ResourceInteractor!(TeamMember, TeamMemberId, MemberInput), IManageMembers {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRspRepository!(TeamMember, TeamMemberId) store() {
    return repos.members;
  }

  protected override string term() {
    return "member";
  }

  protected override string eventPrefix() {
    return "member";
  }

  protected override string writeScope() {
    return maintainScope;
  }

  protected override string[] immutableAttributes() {
    return ["teamId"];
  }

  protected override MemberInput toInput(const TeamMember e) {
    return MemberInput(e.teamId.value, e.userId, e.displayName, e.email, e.functionId.value, cast(string) e.role,
      validityText(e.validFrom), validityText(e.validTo, true));
  }

  protected override void fromInput(TenantId t, ref TeamMember e, MemberInput i, bool creating, const Caller caller) {
    if (i.teamId.strip.length == 0)
      throw RspException.invalid("error.required", "@field.teamId");
    auto team = teamOf(t, i.teamId);
    if (creating && team.status == TeamStatus.archived)
      throw RspException.ruleViolation("rule.teamArchived", team.id.value);
    e.teamId = team.id;
    e.userId = i.userId.strip;
    e.displayName = i.displayName.strip.length ? i.displayName.strip : e.userId;
    e.email = i.email.strip;
    if (i.functionId.strip.length) {
      auto f = functionOf(t, i.functionId);
      if (!f.isActive && f.id != e.functionId)
        throw RspException.ruleViolation("rule.functionInactive", f.id.value);
      e.functionId = f.id;
    } else
      e.functionId = MemberFunctionId.init;
    e.role = parseDomainEnumOr!MemberRole(i.role, MemberRole.responsible, "role");
    e.validFrom = validityTime(i.validFrom, "validFrom");
    e.validTo = validityTime(i.validTo, "validTo", true);
  }

  protected override void beforeSave(TenantId t, ref TeamMember e, bool creating, const string[] changed,
    const Caller caller) {
    foreach (o; repos.members.findByReference(t, "teamId", e.teamId.value))
      if (o.id != e.id && o.userId == e.userId && o.role == e.role && o.functionId == e.functionId)
        throw RspException.conflict("rule.memberExists", e.userId, cast(string) e.role, e.teamId.value);
  }
}

class ManageFunctionsUseCase : ResourceInteractor!(MemberFunction, MemberFunctionId, FunctionInput), IManageFunctions {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRspRepository!(MemberFunction, MemberFunctionId) store() {
    return repos.functions;
  }

  protected override string term() {
    return "function";
  }

  protected override string eventPrefix() {
    return "function";
  }

  protected override string writeScope() {
    return maintainScope;
  }

  protected override FunctionInput toInput(const MemberFunction e) {
    return FunctionInput(e.name, e.description, e.code, cast(string) e.status);
  }

  protected override void fromInput(TenantId t, ref MemberFunction e, FunctionInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.code = i.code.strip.toUpper;
    e.status = parseDomainEnumOr!FunctionStatus(i.status, FunctionStatus.active, "status");
  }

  protected override void beforeSave(TenantId t, ref MemberFunction e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueCode(repos.functions.findAll(t), e, "function");
  }

  protected override Json beforeRemove(TenantId t, const MemberFunction e, const Caller caller) {
    auto id = e.id.value;
    auto used = repos.members.countByReference(t, "functionId", id) + repos.rules.findAll(t)
      .count!(r => r.functionIds.canFind(id)) + repos.definitions.findAll(t).count!(d => d.functionIds.canFind(id));
    if (used > 0)
      throw RspException.ruleViolation("rule.functionInUse", id, used.to!string);
    return Json.emptyObject;
  }
}
