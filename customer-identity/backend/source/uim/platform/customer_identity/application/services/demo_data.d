/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant, created through the driving ports so
/// every business rule applies: the built-in catalogs, a custom catalog
/// with a composite command, input sets (one with a secret), executions
/// (succeeded, failed, one waiting for an approval, one approved, one
/// started by a trigger), schedules (recurring and once), a trigger for
/// critical CPU alerts and a service account. The http steps run against
/// the configured gateway (simulated by default: example.com hosts answer
/// 200, URLs containing "unhealthy" answer 503).
module uim.platform.customer_identity.application.services.demo_data;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(CidPorts ports, TenantId t, UserId actor, long now = 0) {
  auto system = Caller.system(actor.value);
  if (ports.commands.list(t, system).any!(c => !c.builtIn))
    throw CidException.ruleViolation("rule.seedNotEmpty", t.value);
  if (now == 0)
    now = nowStdTime();
  SeedResult r;
  auto anna = Caller.system("anna.dev");
  auto tom = Caller.system("tom.ops");

  // ── catalogs and commands ───────────────────────────────────────────────
  auto before = ports.catalogs.list(t, system).length;
  r.commands = ports.catalogs.loadBuiltIn(t, system);
  ports.catalogs.create(createCommand(t, anna, "acme-operations", CatalogInput("ACME Operations",
      "Runbooks of the ACME online shop", "1.0.0", ["shop"])));
  r.catalogs = ports.catalogs.list(t, system).length - before;
  ports.commands.create(createCommand(t, anna, "shop-recover", CommandInput("acme-operations", "Recover shop",
      "Checks the shop and restarts it if it is unhealthy; notifies the operations channel", "1.1.0",
      `[{"key":"token","type":"secret","required":true},{"key":"webhook","default":"https://chat.example.com/hooks/ops"}]`,
      `[{"name":"recover","kind":"command","config":{"command":"cf-check-and-restart","input.app":"shop-guid",`
      ~ `"input.healthUrl":"https://shop.example.com/health","input.token":"$(.execution.input.token)"}},`
      ~ `{"name":"notify","kind":"command","onError":"continue","config":{"command":"send-notification",`
      ~ `"input.webhook":"$(.execution.input.webhook)","input.message":"shop recovery: restarted=$(.steps.recover.output.restarted)"}}]`,
      `[{"key":"restarted","value":"$(.steps.recover.output.restarted)"}]`, 900, ["shop", "remediation"], false)));
  r.commands++;
  ports.commands.copy(t, CommandId("health-check"), "shop-health-check", "acme-operations", anna);
  r.commands++;

  // ── input sets ──────────────────────────────────────────────────────────
  ports.inputSets.create(createCommand(t, anna, "shop-prod", InputSetInput("Shop production",
      "Cloud Foundry app of the shop in eu10", "cf-restart-app", ["region=eu10", "app=shop-guid",
      "token=demo-token-123"], [])));
  ports.inputSets.create(createCommand(t, anna, "shop-health", InputSetInput("Shop health endpoint",
      "", "health-check", ["url=https://shop.example.com/health"], [])));
  ports.inputSets.create(createCommand(t, anna, "shop-recover-prod", InputSetInput("Shop recovery",
      "", "shop-recover", ["token=demo-token-123"], [])));
  r.inputSets = 3;

  // ── executions ──────────────────────────────────────────────────────────
  void run(Caller who, string command, string inputSet, string[] input, string note = "") {
    ExecuteCommand c;
    c.tenantId = t;
    c.caller = who;
    c.commandId = command;
    c.inputSetId = inputSet;
    c.input = input;
    c.note = note;
    ports.executions.execute(c);
    r.executions++;
  }

  run(tom, "echo", "", ["text=hello automation"]);
  run(tom, "health-check", "shop-health", null, "daily check");
  run(tom, "health-check", "", ["url=https://legacy.example.com/unhealthy"], "legacy API");
  run(anna, "shop-recover", "shop-recover-prod", null, "INC-4711");
  run(tom, "request-approval", "", ["subject=Maintenance window Saturday 22:00"]);
  ports.executions.decide(t, ports.executions.list(t, system).filter!(e => e.isWaiting).front.id, "approve",
    "ok", anna);
  run(anna, "cf-scale-app-approved", "", ["app=shop-guid", "token=demo-token-123", "instances=12"],
    "Black Friday");

  // ── schedules and triggers ──────────────────────────────────────────────
  ports.schedules.create(createCommand(t, tom, "nightly-health", ScheduleInput("Nightly health check",
      "Checks the shop every night at 02:00 UTC", "health-check", "shop-health", null, "recurring", "0 2 * * *", "")));
  ports.schedules.create(createCommand(t, tom, "weekly-restart", ScheduleInput("Weekly restart",
      "Restarts the shop on Sundays at 04:30 UTC", "cf-restart-app", "shop-prod", null, "recurring", "30 4 * * SUN",
      "")));
  ports.schedules.create(createCommand(t, tom, "new-year-scale", ScheduleInput("New year scale-down",
      "Scales the shop down once", "cf-scale-app", "", ["app=shop-guid", "token=demo-token-123", "instances=2"],
      "once", "", isoTimeText(plusDays(now, 30)))));
  ports.schedules.pause(t, ScheduleId("weekly-restart"), tom);
  r.schedules = 3;
  ports.triggers.create(createCommand(t, tom, "cpu-critical", TriggerInput("Critical CPU",
      "Restarts the app named by a critical CPU alert of SAP Alert Notification", "alert.cpu*", "",
      "$(.event.data.severity) == CRITICAL", "cf-restart-app", "shop-prod", ["app=$(.event.data.app)"], true)));
  ports.triggers.create(createCommand(t, tom, "deploy-check", TriggerInput("Check after deployment",
      "Checks the shop after each deployment", "deployment.finished", "ci", "", "health-check", "shop-health", null,
      true)));
  r.triggers = 2;
  r.executions += ports.executions.publish(t, AutomationEvent("alert.cpu.high", "alert-notification",
      ["severity": "CRITICAL", "app": "shop-guid"]), tom).length;

  // ── service accounts ────────────────────────────────────────────────────
  ports.accounts.create(createCommand(t, system, "alert-notification", AccountInput("SAP Alert Notification",
      "Publishes alerts as events", ["Execute"], "active", "")));
  ports.accounts.rotateSecret(t, ServiceAccountId("alert-notification"), system);
  ports.accounts.create(createCommand(t, system, "ci-pipeline", AccountInput("CI/CD pipeline",
      "Runs health checks after deployments", ["Execute"], "active", isoDateText(plusDays(now, 10)))));
  ports.accounts.rotateSecret(t, ServiceAccountId("ci-pipeline"), system);
  r.accounts = 2;
  return r;
}
