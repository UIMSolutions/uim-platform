/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Situations (IManageSituations): reported for active templates, automated
/// by the first matching rule of the template, processed along the state
/// machine (assign, start, escalate, resolve with an action, dismiss,
/// reopen). Closed situations cannot be edited.
module uim.platform.situation_automation.application.usecases.situations;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// Who resolves situations by rule.
enum string automationActor = "automation";

class ManageSituationsUseCase : ResourceInteractor!(Situation, SituationId, SituationInput), IManageSituations {
  this(SituationAutomationRepositories repos, IClock clock, IAuditTrail audit, ISituationAutomationUnitOfWork unitOfWork, SituationAutomationPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ISituationAutomationRepository!(Situation, SituationId) store() {
    return repos.situations;
  }

  protected override string term() {
    return "situation";
  }

  protected override string eventPrefix() {
    return "situation";
  }

  protected override string writeScope() {
    return processScope;
  }

  protected override string[] immutableAttributes() {
    return ["situationTemplateId"];
  }

  protected override SituationInput toInput(const Situation e) {
    return inputOf!SituationInput(e);
  }

  protected override void fromInput(TenantId t, ref Situation e, SituationInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    if (!creating)
      return;
    auto tpl = templateOf(t, e.situationTemplateId.value);
    if (!tpl.isActive)
      throw SituationAutomationException.ruleViolation("rule.templateInactive", tpl.name);
    if (i.severity.strip.length == 0)
      e.severity = tpl.severity;
    e.entityType = tpl.entityType;
    e.status = SituationStatus.open;
    e.detectedAt = now;
    e.statusChangedAt = e.detectedAt;
    e.dueAt = dueAtFor(e.detectedAt, tpl.resolutionHours);
  }

  protected override void beforeSave(TenantId t, ref Situation e, bool creating, const string[] changed,
    const Caller caller) {
    if (!creating && e.isClosed)
      throw SituationAutomationException.ruleViolation("rule.situationClosed", e.name);
  }

  /// Reported situations are automated at once.
  override Situation create(CreateCommand!SituationInput c) {
    auto e = super.create(c);
    automate(c.tenantId, e, c.caller.user);
    return e;
  }

  /// Deleting needs Manage (processors close situations instead).
  override void remove(TenantId t, SituationId id, const Caller caller) {
    caller.require(manageScope);
    super.remove(t, id, caller);
  }

  Situation assign(TenantId t, SituationId id, string user, const Caller caller) {
    auto e = writable(t, id, caller);
    if (e.isClosed)
      throw SituationAutomationException.ruleViolation("rule.situationClosed", e.name);
    auto u = user.strip;
    if (u.length)
      requireId(u, "assignedTo");
    e.assignedTo = u;
    stampUpdated(e, caller.user, now);
    repos.situations.save(e);
    auto data = auditData(e);
    data["assignedTo"] = u;
    emit("situation.assigned", t, caller.user, e.id.value, data);
    return e;
  }

  Situation resolve(ResolveSituationRequest r) {
    auto e = writable(r.tenantId, SituationId(r.id), r.caller);
    requireTransition(e, SituationStatus.resolved);
    if (r.actionId.strip.length) {
      auto a = actionOf(r.tenantId, r.actionId.strip);
      if (!a.isActive)
        throw SituationAutomationException.ruleViolation("rule.actionInactive", a.name);
      e.actionId = a.id;
    }
    close(e, ResolutionType.manual, r.caller.user.value);
    return transition(r.tenantId, e, SituationStatus.resolved, r.message, "situation.resolved", r.caller);
  }

  Situation dismiss(TenantId t, SituationId id, string message, const Caller caller) {
    auto e = writable(t, id, caller);
    requireTransition(e, SituationStatus.dismissed);
    close(e, ResolutionType.dismissed, caller.user.value);
    return transition(t, e, SituationStatus.dismissed, message, "situation.dismissed", caller);
  }

  Situation escalate(TenantId t, SituationId id, string message, const Caller caller) {
    auto e = writable(t, id, caller);
    requireTransition(e, SituationStatus.escalated);
    return transition(t, e, SituationStatus.escalated, message, "situation.escalated", caller);
  }

  Situation changeStatus(TenantId t, SituationId id, string status, string message, const Caller caller) {
    auto to = parseDomainEnum!SituationStatus(status, "status");
    final switch (to) {
    case SituationStatus.resolved:
      return resolve(ResolveSituationRequest(t, Caller(caller.user, caller.scopes.dup, caller.trusted), id.value, "", message));
    case SituationStatus.dismissed:
      return dismiss(t, id, message, caller);
    case SituationStatus.escalated:
      return escalate(t, id, message, caller);
    case SituationStatus.open:
    case SituationStatus.inProgress:
      auto e = writable(t, id, caller);
      requireTransition(e, to);
      auto reopening = e.isClosed;
      if (reopening) {
        e.resolution = ResolutionType.none;
        e.actionId = SituationActionId.init;
        e.ruleId = AutomationRuleId.init;
        e.resolvedBy = "";
        e.resolvedAt = 0;
      }
      return transition(t, e, to, message, reopening ? "situation.reopened" : "situation.statusChanged", caller);
    }
  }

  Situation applyRules(TenantId t, SituationId id, const Caller caller) {
    auto e = writable(t, id, caller);
    if (e.isClosed)
      throw SituationAutomationException.ruleViolation("rule.situationClosed", e.name);
    if (!automate(t, e, caller.user))
      throw SituationAutomationException.ruleViolation("rule.noRuleMatched",
        templateOf(t, e.situationTemplateId.value).name, e.name);
    return e;
  }

  // ── helpers ─────────────────────────────────────────────────────────────

  /// Run the first matching rule of the template (if any) on the situation;
  /// returns true if one ran.
  private bool automate(TenantId t, ref Situation e, UserId actor) @trusted {
    auto rule = ruleToRun(repos.rules.findByReference(t, "situationTemplateId", e.situationTemplateId.value), e,
      (SituationActionId id) {
      auto a = repos.actions.findById(t, id);
      return !a.isNull && a.isActive;
    });
    if (rule.isNull)
      return false;
    auto at = now;
    auto from = e.status;
    batch(() {
      rule.executions++;
      rule.lastExecutedAt = at;
      repos.rules.save(rule);
      e.actionId = rule.actionId;
      e.ruleId = rule.id;
      if (rule.autoResolve) {
        close(e, ResolutionType.automatic, automationActor);
        e.status = SituationStatus.resolved;
        e.statusMessage = rule.name;
        e.statusChangedAt = at;
      }
      stampUpdated(e, actor, at);
      repos.situations.save(e);
    });
    emit("automationRule.executed", t, actor, rule.id.value, Json(["name": Json(rule.name),
      "situationId": Json(e.id.value), "actionId": Json(rule.actionId.value), "autoResolve": Json(rule.autoResolve)]));
    if (rule.autoResolve) {
      auto data = auditData(e);
      data["from"] = cast(string) from;
      data["to"] = cast(string) e.status;
      data["ruleId"] = rule.id.value;
      emit("situation.automated", t, actor, e.id.value, data);
    }
    return true;
  }

  private Situation writable(TenantId t, SituationId id, const Caller caller) {
    caller.require(processScope);
    return get(t, id, caller);
  }

  private void close(ref Situation e, ResolutionType resolution, string by) {
    e.resolution = resolution;
    e.resolvedBy = by;
    e.resolvedAt = now;
  }

  private static void requireTransition(const Situation e, SituationStatus to) {
    if (!canTransition(e.status, to))
      throw SituationAutomationException.ruleViolation("rule.situationTransition", e.name,
        "@situationStatus." ~ cast(string) e.status, "@situationStatus." ~ cast(string) to);
  }

  private Situation transition(TenantId t, Situation e, SituationStatus to, string message, string event,
    const Caller caller) {
    requireMaxLength(message, 1000, "statusMessage");
    auto from = e.status;
    e.status = to;
    e.statusMessage = message.strip;
    e.statusChangedAt = now;
    e.validate();
    stampUpdated(e, caller.user, now);
    repos.situations.save(e);
    auto data = auditData(e);
    data["from"] = cast(string) from;
    data["to"] = cast(string) to;
    if (message.strip.length)
      data["message"] = message.strip;
    emit(event, t, caller.user, e.id.value, data);
    return e;
  }
}
