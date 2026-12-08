/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The routing configuration: conditions, actions and subscriptions
/// (Configure; enabling, disabling, snoozing and test notifications:
/// Operate).
///
/// Names are unique per tenant (case insensitive). A condition or action
/// used by a subscription cannot be deleted, nor an action that is the
/// fallback of another one. Fallbacks are one level deep: a fallback action
/// has no fallback itself. Subscriptions reference existing conditions and
/// actions.
module uim.platform.alert_notification.application.usecases.configuration;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

class ManageConditionsUseCase : ResourceInteractor!(Condition, ConditionId, ConditionInput), IManageConditions {
  this(AnsRepositories repos, IClock clock, IAuditTrail audit, IAnsUnitOfWork unitOfWork, AnsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IAnsRepository!(Condition, ConditionId) store() {
    return repos.conditions;
  }

  protected override string term() {
    return "condition";
  }

  protected override string eventPrefix() {
    return "condition";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override ConditionInput toInput(const Condition e) {
    return ConditionInput(e.name, e.description, cast(string) e.propertyKey, e.tagKey, cast(string) e.predicate,
      e.propertyValue, e.mandatory, e.labels.dup);
  }

  protected override void fromInput(TenantId t, ref Condition e, ConditionInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.propertyKey = parseDomainEnumOr!PropertyKey(i.propertyKey, PropertyKey.eventType, "propertyKey");
    e.tagKey = i.tagKey.strip;
    e.predicate = parseDomainEnumOr!Predicate(i.predicate, Predicate.equals, "predicate");
    e.propertyValue = needsValue(e.predicate) ? i.propertyValue.strip : "";
    // enumerated properties are kept canonical ("ERROR" → "error")
    if (e.propertyKey == PropertyKey.severity && e.propertyValue.length && isValidEnumText!EventSeverity(e.propertyValue))
      e.propertyValue = cast(string) parseDomainEnum!EventSeverity(e.propertyValue, "propertyValue");
    if (e.propertyKey == PropertyKey.category && e.propertyValue.length && isValidEnumText!EventCategory(e.propertyValue))
      e.propertyValue = cast(string) parseDomainEnum!EventCategory(e.propertyValue, "propertyValue");
    e.mandatory = i.mandatory;
    e.labels = cleanList(i.labels);
  }

  protected override void beforeSave(TenantId t, ref Condition e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.conditions.findAll(t), e, "condition");
  }

  protected override Json beforeRemove(TenantId t, const Condition e, const Caller caller) {
    auto used = repos.subscriptions.findAll(t).count!(s => s.conditionIds.canFind(e.id.value));
    if (used > 0)
      throw AnsException.ruleViolation("rule.conditionInUse", e.name, used.to!string);
    return Json.emptyObject;
  }
}

/// True if the text names a value of the enum.
bool isValidEnumText(E)(string text) {
  try {
    parseDomainEnum!E(text, "value");
    return true;
  } catch (AlertNotificationException) {
    return false;
  }
}

class ManageActionsUseCase : ResourceInteractor!(Action, ActionId, ActionInput), IManageActions {
  protected DeliveryDispatcher dispatcher;

  this(AnsRepositories repos, IClock clock, IAuditTrail audit, IAnsUnitOfWork unitOfWork, AnsPolicy policy,
    DeliveryDispatcher dispatcher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.dispatcher = dispatcher;
  }

  protected override IAnsRepository!(Action, ActionId) store() {
    return repos.actions;
  }

  protected override string term() {
    return "action";
  }

  protected override string eventPrefix() {
    return "action";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override ActionInput toInput(const Action e) {
    return ActionInput(e.name, e.description, cast(string) e.type_, cast(string) e.state, e.destination,
      e.fallbackActionId, e.labels.dup);
  }

  protected override void fromInput(TenantId t, ref Action e, ActionInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.type_ = parseDomainEnumOr!ActionType(i.type_, ActionType.store, "type");
    e.state = parseDomainEnumOr!ResourceState(i.state, ResourceState.enabled, "state");
    e.destination = e.type_ == ActionType.email ? emailList(i.destination).join(", ") : i.destination.strip;
    e.fallbackActionId = i.fallbackActionId.strip;
    e.labels = cleanList(i.labels);
  }

  protected override void beforeSave(TenantId t, ref Action e, bool creating, const string[] changed,
    const Caller caller) {
    auto all = repos.actions.findAll(t);
    requireUniqueName(all, e, "action");
    if (e.fallbackActionId.length) {
      auto fallback = actionOf(t, e.fallbackActionId);
      if (fallback.fallbackActionId.length)
        throw AnsException.ruleViolation("rule.fallbackChain", fallback.name);
    }
    // an action that is a fallback cannot get a fallback itself
    if (e.fallbackActionId.length)
      foreach (o; all)
        if (o.id != e.id && o.fallbackActionId == e.id.value)
          throw AnsException.ruleViolation("rule.fallbackChain", e.name);
  }

  protected override Json beforeRemove(TenantId t, const Action e, const Caller caller) {
    auto used = repos.subscriptions.findAll(t).count!(s => s.actionIds.canFind(e.id.value));
    if (used > 0)
      throw AnsException.ruleViolation("rule.actionInUse", e.name, used.to!string);
    foreach (o; repos.actions.findAll(t))
      if (o.fallbackActionId == e.id.value)
        throw AnsException.ruleViolation("rule.actionIsFallback", e.name, o.name);
    return Json.emptyObject;
  }

  Action setState(TenantId t, ActionId id, string state, const Caller caller) {
    caller.require(operateScope);
    auto e = get(t, id, caller);
    auto to = parseDomainEnum!ResourceState(state, "state");
    if (e.state == to)
      return e;
    e.state = to;
    stampUpdated(e, caller.user, now);
    repos.actions.save(e);
    emit("action." ~ cast(string) to, t, caller.user, id.value);
    return e;
  }

  Delivery sendTest(TenantId t, ActionId id, const Caller caller) {
    caller.require(operateScope);
    auto a = get(t, id, caller);
    if (!a.isEnabled)
      throw AnsException.ruleViolation("rule.actionDisabled", a.name);
    AlertEvent probe;
    probe.id = AlertEventId("test-" ~ newResourceId());
    probe.tenantId = t;
    probe.eventType = "AlertNotificationTest";
    probe.category = EventCategory.notification;
    probe.severity = EventSeverity.info;
    probe.subject = "Test notification of action '" ~ a.name ~ "'";
    probe.body = "Sent by " ~ caller.user.value ~ " to check the destination of the action.";
    probe.eventTimestamp = now;
    Delivery d;
    batch(() { d = dispatcher.sendTest(t, caller.user, a, probe); });
    emit("action.tested", t, caller.user, id.value, Json([
        "delivery": Json(d.id.value), "status": Json(cast(string) d.status)
      ]));
    return d;
  }
}

class ManageSubscriptionsUseCase : ResourceInteractor!(Subscription, SubscriptionId, SubscriptionInput),
IManageSubscriptions {
  this(AnsRepositories repos, IClock clock, IAuditTrail audit, IAnsUnitOfWork unitOfWork, AnsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IAnsRepository!(Subscription, SubscriptionId) store() {
    return repos.subscriptions;
  }

  protected override string term() {
    return "subscription";
  }

  protected override string eventPrefix() {
    return "subscription";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override SubscriptionInput toInput(const Subscription e) {
    return SubscriptionInput(e.name, e.description, e.conditionIds.dup, e.actionIds.dup, cast(string) e.state,
      e.labels.dup);
  }

  protected override void fromInput(TenantId t, ref Subscription e, SubscriptionInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.conditionIds = cleanList(i.conditionIds);
    e.actionIds = cleanList(i.actionIds);
    e.state = parseDomainEnumOr!ResourceState(i.state, ResourceState.enabled, "state");
    e.labels = cleanList(i.labels);
  }

  protected override void beforeSave(TenantId t, ref Subscription e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.subscriptions.findAll(t), e, "subscription");
    foreach (c; e.conditionIds)
      conditionOf(t, c);
    foreach (a; e.actionIds)
      actionOf(t, a);
  }

  Subscription setState(TenantId t, SubscriptionId id, string state, const Caller caller) {
    caller.require(operateScope);
    auto e = get(t, id, caller);
    auto to = parseDomainEnum!ResourceState(state, "state");
    if (e.state == to)
      return e;
    e.state = to;
    stampUpdated(e, caller.user, now);
    repos.subscriptions.save(e);
    emit("subscription." ~ cast(string) to, t, caller.user, id.value);
    return e;
  }

  Subscription snooze(TenantId t, SubscriptionId id, long minutes, const Caller caller) {
    caller.require(operateScope);
    auto e = get(t, id, caller);
    if (minutes < 0 || minutes * 60 > maxSnoozeSeconds)
      throw AnsException.ruleViolation("rule.snoozeRange");
    auto at = now;
    e.snoozedUntil = minutes == 0 ? 0 : plusSeconds(at, minutes * 60);
    stampUpdated(e, caller.user, at);
    repos.subscriptions.save(e);
    emit(minutes == 0 ? "subscription.resumed" : "subscription.snoozed", t, caller.user, id.value, Json([
        "until": Json(isoTimeText(e.snoozedUntil))
      ]));
    return e;
  }
}
