/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive,
/// so "TIMED_OUT", "timed-out" and "timedOut" name the same status).
module uim.platform.automation_pilot.domain.enumerations.automation;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// What a step of a command does (its executor).
enum StepKind : string {
  echo = "echo", /// outputs are the evaluated templates of its configuration
  http = "http", /// an HTTP request (simulated unless outbound HTTP is allowed)
  condition = "condition", /// fails (or stops the command) if the expression is false
  command = "command", /// runs another command with the configured inputs
  approval = "approval", /// waits until someone else approves or rejects (four eyes)
  fail = "fail" /// fails the execution with a message
}

/// What happens when a step fails.
enum ErrorPolicy : string {
  fail = "fail", /// the execution fails
  continue_ = "continue" /// the next step runs; the step is marked failed
}

/// Type of a command parameter (an input value).
enum ParameterType : string {
  string_ = "string",
  number = "number",
  boolean_ = "boolean",
  secret = "secret", /// masked in every response and never stored with finished executions
  json = "json"
}

/// Lifecycle of an execution:
///   running → succeeded | failed | waiting (approval step)
///   waiting → running (approved) | failed (rejected) | cancelled | timedOut
enum ExecutionStatus : string {
  running = "running",
  waiting = "waiting",
  succeeded = "succeeded",
  failed = "failed",
  cancelled = "cancelled",
  timedOut = "timedOut"
}

/// Outcome of one step of an execution.
enum StepStatus : string {
  succeeded = "succeeded",
  failed = "failed",
  skipped = "skipped",
  waiting = "waiting",
  approved = "approved",
  rejected = "rejected"
}

/// How an execution started.
enum ExecutionTrigger : string {
  manual = "manual", /// a user (UI, REST, OData, CLI)
  schedule = "schedule", /// a due schedule (housekeeping worker)
  event = "event", /// a published event matched a trigger
  retry = "retry" /// a retry of a failed execution
}

/// Decision on a waiting approval step.
enum ApprovalDecision : string {
  approve = "approve",
  reject = "reject"
}

/// A schedule runs once at a time or recurring by a cron expression.
enum ScheduleKind : string {
  once = "once",
  recurring = "recurring"
}

/// active → paused ⇄ active; once schedules are completed after their run.
enum ScheduleStatus : string {
  active = "active",
  paused = "paused",
  completed = "completed"
}

enum AccountStatus : string {
  active = "active",
  revoked = "revoked"
}

/// Git hosting of a content connector.
enum ConnectorKind : string {
  github = "github",
  gitlab = "gitlab",
  bitbucket = "bitbucket",
  azureRepos = "azure-repos",
  other = "other"
}

/// Subscription plan of a tenant (default quotas).
enum TenantPlan : string {
  free = "free",
  standard = "standard",
  enterprise = "enterprise"
}

/// A suspended tenant cannot log in or call the service.
enum TenantStatus : string {
  active = "active",
  suspended = "suspended"
}

/// How a tenant was registered: by an administrator of the provider, or by
/// a SaaS subscription (SAP BTP saas-registry) — then without a local
/// administrator (the users come from XSUAA).
enum TenantOrigin : string {
  manual = "manual",
  subscription = "subscription"
}

/// Urgency of a notification of the header.
enum NotificationPriority : string {
  low = "low",
  medium = "medium",
  high = "high"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens, service account secrets
  administration = "administration", /// users, roles, tenants, log purge
  configuration = "configuration", /// catalogs, commands, input sets, schedules, triggers, accounts, connectors
  operation = "operation", /// executions, events, backups, restores
  system = "system" /// start, demo content, housekeeping
}

/// Executions that will not change any more.
bool isFinished(ExecutionStatus s) pure {
  return s != ExecutionStatus.running && s != ExecutionStatus.waiting;
}

/// HTTP methods of the http step.
enum string[] httpMethods = ["GET", "POST", "PUT", "PATCH", "DELETE", "HEAD"];

///
unittest {
  assert(isFinished(ExecutionStatus.failed) && !isFinished(ExecutionStatus.waiting) && !isFinished(ExecutionStatus.running));
  assert(cast(string) ErrorPolicy.continue_ == "continue" && cast(string) ParameterType.boolean_ == "boolean");
  assert(cast(string) ConnectorKind.azureRepos == "azure-repos");
}
