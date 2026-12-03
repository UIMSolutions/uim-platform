/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Agent determination (Determine; a simulation needs Read only) and the
/// determination log (read: Read; delete and purge: Admin).
///
/// The context is given by id or found by the object type. Every real
/// determination is logged — also the failed ones (unknown or inactive
/// context, wrong object type), which then throw. Simulations evaluate the
/// same way at any time ("at") and store nothing.
module uim.platform.responsibility.application.usecases.determination;

import core.time : MonoTime;
import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// The organization for one determination: teams and members read once.
class RepositoryTeamDirectory : ITeamDirectory {
  protected RspRepositories repos;
  protected TenantId tenant;
  protected Team[string] teams;
  protected TeamMember[][string] members_;

  this(RspRepositories repos, TenantId tenant) {
    this.repos = repos;
    this.tenant = tenant;
  }

  Team team(TeamId id) {
    if (id.isNull)
      return Team.init;
    if (auto t = id.value in teams)
      return *t;
    auto t = repos.teams.findById(tenant, id);
    teams[id.value] = t;
    return t;
  }

  TeamMember[] members(TeamId id) {
    if (auto m = id.value in members_)
      return *m;
    auto m = repos.members.findByReference(tenant, "teamId", id.value);
    members_[id.value] = m;
    return m;
  }
}

class DetermineAgentsUseCase : RspInteractor, IDetermineAgents {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  DeterminationLog determine(DetermineRequest r) {
    r.caller.require(r.simulate ? readScope : determineScope);
    auto started = MonoTime.currTime;
    auto t = r.tenantId;
    auto attributes = parseAttributes(r.attributes);
    auto at = r.at.strip.length ? parseIsoTime(r.at, "date") : now;
    string[] roles;
    foreach (role; cleanList(r.roles))
      roles ~= cast(string) parseDomainEnum!MemberRole(role, "roles");
    requireMaxLength(r.objectId.strip, 256, "objectId");
    requireMaxLength(r.callerApp.strip, 100, "callerApp");
    if (r.objectType.strip.length)
      requireObjectType(r.objectType.strip);

    DeterminationLog log;
    stampCreated!(DeterminationLog, DeterminationLogId)(log, t, r.caller.user, newResourceId(), nextTime);
    log.contextId = ResponsibilityContextId(r.contextId.strip);
    log.objectType = r.objectType.strip;
    log.objectId = r.objectId.strip;
    log.callerApp = r.callerApp.strip;
    log.attributes = attributes.length ? attributes.toString : "";

    // the context: by id or by object type
    ResponsibilityContext context;
    if (r.contextId.strip.length) {
      context = repos.contexts.findById(t, ResponsibilityContextId(r.contextId.strip));
      if (context.isNull)
        failed(r, log, started, RspException.notFound("context", r.contextId.strip));
    } else if (r.objectType.strip.length) {
      import std.uni : icmp;

      foreach (c; repos.contexts.findAll(t))
        if (icmp(c.objectType, r.objectType.strip) == 0)
          context = c;
      if (context.isNull)
        failed(r, log, started, RspException.ruleViolation("rule.noContext", r.objectType.strip));
    } else
      throw RspException.invalid("rule.contextOrType");
    log.contextId = context.id;
    if (log.objectType.length == 0)
      log.objectType = context.objectType;
    if (!context.isActive)
      failed(r, log, started, RspException.ruleViolation("rule.contextInactive", context.id.value));
    if (r.objectType.strip.length && !sameText(r.objectType, context.objectType))
      failed(r, log, started, RspException.ruleViolation("rule.objectTypeMismatch", context.id.value,
          context.objectType, r.objectType.strip));

    auto outcome = determineAgents(context, repos.rules.findByReference(t, "contextId", context.id.value),
      repos.definitions.findByReference(t, "contextId", context.id.value), new RepositoryTeamDirectory(repos, t),
      DeterminationQuery(attributes, at, roles));
    log.status = outcome.status;
    log.agents = outcome.agents.map!(a => a.userId).array;
    log.agentDetails = outcome.agents.map!(a => a.toDetail).array;
    log.ruleId = outcome.ruleId;
    log.definitionId = outcome.definitionId;
    log.teamId = outcome.teamId;
    log.evaluatedRules = outcome.evaluatedRules;
    log.messageKey = outcome.messageKey;
    log.messageArgs = outcome.messageArgs;
    log.durationMicros = (MonoTime.currTime - started).total!"usecs";
    if (!r.simulate) {
      repos.determinations.save(log);
      emit(log.succeeded ? "determination.succeeded" : "determination.noAgentFound", t, r.caller.user, log.id.value,
        Json([
          "context": Json(context.id.value), "object": Json(log.objectId), "agents": Json(log.agents.length),
          "rule": Json(log.ruleId.value), "definition": Json(log.definitionId.value), "caller": Json(log.callerApp)
        ]));
    }
    return log;
  }

  /// Log a failed determination (not for simulations), then throw.
  protected void failed(DetermineRequest r, ref DeterminationLog log, MonoTime started, ResponsibilityException e) {
    if (!r.simulate) {
      log.status = DeterminationStatus.error_;
      log.messageKey = e.key;
      log.messageArgs = e.args.dup;
      log.durationMicros = (MonoTime.currTime - started).total!"usecs";
      repos.determinations.save(log);
      emit("determination.error", r.tenantId, r.caller.user, log.id.value, Json([
          "context": Json(log.contextId.value), "object": Json(log.objectId), "reason": Json(e.key)
        ]));
    }
    throw e;
  }
}

class DeterminationLogsUseCase : RspInteractor, IDeterminationLogs {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  DeterminationLog[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    auto entries = repos.determinations.findAll(t);
    entries.reverse();
    return entries;
  }

  DeterminationLog get(TenantId t, DeterminationLogId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.determinations.findById(t, id), "determinationLog", id.value);
  }

  void remove(TenantId t, DeterminationLogId id, const Caller caller) {
    caller.require(adminScope);
    if (!repos.determinations.removeById(t, id))
      throw RspException.notFound("determinationLog", id.value);
    emit("log.determinationDeleted", t, caller.user, id.value);
  }

  PurgeResult purge(TenantId t, const Caller caller) {
    caller.require(adminScope);
    PurgeResult r;
    batch(() {
      r.entries = repos.determinations.removeBefore(t, plusDays(now, -policy.determinationRetentionDays));
    });
    if (r.entries > 0)
      emit("log.determinationsPurged", t, caller.user, t.value, Json([
          "entries": Json(r.entries), "retentionDays": Json(policy.determinationRetentionDays)
        ]));
    return r;
  }
}
