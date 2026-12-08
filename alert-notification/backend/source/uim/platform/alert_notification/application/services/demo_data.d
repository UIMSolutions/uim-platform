/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant, created through the driving ports so
/// every business rule applies: conditions on severity, event type, region,
/// category and tags; actions of every kind (one disabled, one whose
/// endpoint is unreachable — its deliveries wait for retries and finally go
/// to its fallback); four subscriptions (one snoozed); and six events with
/// their routing (delivered, pending, unmatched) plus a test notification.
module uim.platform.alert_notification.application.services.demo_data;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(AnsPorts ports, TenantId t, UserId actor) {
  auto system = Caller.system(actor.value);
  if (ports.conditions.list(t, system).length > 0 || ports.actions.list(t, system).length > 0
    || ports.subscriptions.list(t, system).length > 0)
    throw AnsException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;

  // ── conditions ──────────────────────────────────────────────────────────
  void condition(string id, string name, string key, string predicate, string value, bool mandatory = false,
    string tagKey = "") {
    ports.conditions.create(createCommand(t, system, id, ConditionInput(name, "", key, tagKey, predicate, value,
        mandatory, [])));
    r.conditions++;
  }

  condition("critical", "Severity error or fatal", "severity", "greaterThan", "warning");
  condition("above-info", "Severity above info", "severity", "greaterThan", "info");
  condition("deployment-failed", "Deployment failed", "eventType", "equals", "DeploymentFailed");
  condition("app-crashed", "Application crashed", "eventType", "equals", "AppCrashed");
  condition("eu-regions", "European regions", "region", "startsWith", "eu");
  condition("production", "Production landscape", "tag", "equals", "prod", true, "env");
  condition("security-events", "Security events", "eventType", "startsWith", "security.");

  // ── actions ─────────────────────────────────────────────────────────────
  void action(string id, string name, string type, string destination, string fallback = "",
    string state = "enabled") {
    ports.actions.create(createCommand(t, system, id, ActionInput(name, "", type, state, destination, fallback, [])));
    r.actions++;
  }

  action("event-store", "Event store", "store", "");
  action("ops-mail", "Operations e-mail", "email", "ops@example.com, oncall@example.com");
  action("ops-slack", "Slack #ops-alerts", "slack", "https://hooks.slack.example.com/services/T000/B000/XXXX",
    "ops-mail");
  action("pagerduty", "PagerDuty on-call", "pagerDuty", "https://events.pagerduty.example.com/v2/enqueue");
  action("legacy-webhook", "Legacy monitoring webhook", "webhook", "https://monitoring.legacy.invalid/hooks/alerts",
    "ops-mail");
  action("teams-dev", "Teams channel (developers)", "msTeams", "https://outlook.office.example.com/webhook/dev",
    "", "disabled");

  // ── subscriptions ───────────────────────────────────────────────────────
  void subscription(string id, string name, string[] conditions, string[] actions) {
    ports.subscriptions.create(createCommand(t, system, id, SubscriptionInput(name, "", conditions, actions,
        "enabled", [])));
    r.subscriptions++;
  }

  subscription("prod-critical", "Critical production alerts", ["production", "critical"],
    ["pagerduty", "ops-slack", "event-store"]);
  subscription("deployments-eu", "Deployments in Europe", ["deployment-failed", "app-crashed", "eu-regions"],
    ["ops-mail", "legacy-webhook"]);
  subscription("store-warnings", "Keep every warning", ["above-info"], ["event-store", "teams-dev"]);
  subscription("security", "Security events", ["security-events"], ["ops-mail"]);
  ports.subscriptions.snooze(t, SubscriptionId("security"), 120, system);

  // ── events ──────────────────────────────────────────────────────────────
  void event(string type, string category, string severity, string subject, string region, string resource,
    string[] tags) {
    ports.events.create(createCommand(t, system, "", EventInput(type, category, severity, subject,
        "Reported by the demo content.", region, resource, "Cloud Foundry Application", resource ~ "-0", tags, "")));
    r.events++;
  }

  event("DeploymentFailed", "exception", "error", "Deployment of 'orders' failed", "eu10", "orders",
    ["env=prod", "team=commerce"]);
  event("AppCrashed", "alert", "fatal", "Application 'billing' crashed 3 times", "us10", "billing",
    ["env=prod", "team=finance"]);
  event("HighMemoryUsage", "alert", "warning", "Memory of 'catalog' above 90 %", "eu20", "catalog",
    ["env=dev"]);
  event("BackupCompleted", "notification", "info", "Nightly backup completed", "eu10", "postgres", ["env=prod"]);
  event("security.LoginBurst", "alert", "error", "120 failed logins in 5 minutes", "eu10", "identity",
    ["env=prod"]);
  event("DeploymentFailed", "exception", "warning", "Deployment of 'search' needs a retry", "eu20", "search",
    ["env=staging"]);

  ports.actions.sendTest(t, ActionId("ops-slack"), system);
  r.deliveries = ports.deliveries.list(t, system).length;
  return r;
}
