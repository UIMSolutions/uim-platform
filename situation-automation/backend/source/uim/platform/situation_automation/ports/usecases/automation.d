/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Use cases of the automation model and of the platform around it.
///
/// Reading needs Read; reporting and processing situations Process;
/// maintaining templates, actions and rules, activating templates and
/// deleting situations Manage. Admin may do everything.
module uim.platform.situation_automation.ports.usecases.automation;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// Situation templates: names are unique per tenant; quota of the plan.
/// Deleting one is refused while it has open situations; its closed
/// situations and its rules go with it.
interface IManageTemplates : IManageResource!(SituationTemplate, SituationTemplateId, TemplateInput) {
  /// draft | inactive → active: the template detects situations (Manage).
  SituationTemplate activate(TenantId t, SituationTemplateId id, const Caller caller);
  /// active → inactive: no new situations (Manage).
  SituationTemplate deactivate(TenantId t, SituationTemplateId id, const Caller caller);
}

/// Situations: reported for an active template (Process); the first matching
/// rule of the template runs at once. Processing follows the state machine
/// (see canTransition); closed situations cannot be changed.
interface IManageSituations : IManageResource!(Situation, SituationId, SituationInput) {
  /// Set (or clear with "") the processor (Process).
  Situation assign(TenantId t, SituationId id, string user, const Caller caller);
  /// Close as resolved, optionally running an action of the catalog (Process).
  Situation resolve(ResolveSituationRequest r);
  /// Close as not relevant (Process).
  Situation dismiss(TenantId t, SituationId id, string message, const Caller caller);
  /// Hand over to the next level (Process).
  Situation escalate(TenantId t, SituationId id, string message, const Caller caller);
  /// Any allowed transition: inProgress, open (reopen), … (Process).
  Situation changeStatus(TenantId t, SituationId id, string status, string message, const Caller caller);
  /// Evaluate the rules of the template again and run the first match;
  /// ruleViolation if none matches (Process).
  Situation applyRules(TenantId t, SituationId id, const Caller caller);
}

/// The action catalog (Manage). Actions used by rules cannot be deleted.
interface IManageActions : IManageResource!(SituationAction, SituationActionId, ActionInput) {
}

/// Automation rules of a template (Manage); quota of active rules.
interface IManageRules : IManageResource!(AutomationRule, AutomationRuleId, RuleInput) {
}

/// The tenant registry (Admin of the provider tenant). Creating an entry
/// onboards the tenant (built-in roles, its administrator); deleting one
/// offboards it (all its data is removed).
interface IManageTenants : IManageResource!(TenantEntry, TenantEntryId, TenantInput) {
  /// The entry of a tenant (TenantEntry.init if it is not registered).
  TenantEntry entryOf(TenantId t);
  /// Is the tenant usable (not suspended)?
  bool isActive(TenantId t);
  /// The quotas of a tenant (unregistered: unlimited).
  TenantQuota quotaOf(TenantId t);
  /// Active registered tenants (worker).
  string[] activeTenants();
  /// The provider tenant.
  TenantId provider();
}

/// Periodic work of a tenant.
interface IHousekeeping {
  /// Escalate overdue situations; purge closed situations and the audit log
  /// beyond their retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
