/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant, created through the driving ports so
/// every business rule applies: three service instances (development,
/// staging, production), flags of every type — on, off, archived, a
/// temporary flag that has expired and one that expires soon — targeting
/// rules of every kind (beta testers, a 25 % rollout, countries, plans,
/// app versions), a copy promoted from development to production and a
/// few evaluations for the counters.
module uim.platform.feature_flags.application.services.demo_data;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(FflPorts ports, TenantId t, UserId actor, long now = 0) {
  auto system = Caller.system(actor.value);
  if (ports.instances.list(t, system).length > 0)
    throw FflException.ruleViolation("rule.seedNotEmpty", t.value);
  if (now == 0)
    now = nowStdTime();
  SeedResult r;

  // ── service instances ───────────────────────────────────────────────────
  void instance(string id, string name, string environment, string description) {
    ports.instances.create(createCommand(t, system, id, InstanceInput(name, description, environment, [])));
    r.instances++;
  }

  instance("web-shop-dev", "Web shop (development)", "development", "Flags of the web shop in development");
  instance("web-shop-prod", "Web shop (production)", "production", "Flags of the live web shop");
  instance("mobile-app", "Mobile app", "staging", "Flags of the iOS and Android app (beta channel)");

  // ── flags ───────────────────────────────────────────────────────────────
  void flag(string id, string instanceId, string name, string type, string state, string[] variations,
    string defaultVariation, string offVariation, string description, long expiresInDays = 0, string owner = "") {
    auto expires = expiresInDays == 0 ? "" : isoTimeText(plusDays(now, expiresInDays));
    ports.flags.create(createCommand(t, system, id, FlagInput(instanceId, name, description, type, state, variations,
        defaultVariation, offVariation, expires, owner, [])));
    r.flags++;
  }

  flag("dev-new-checkout", "web-shop-dev", "new-checkout", "boolean", "enabled", null, "true", "false",
    "One-page checkout", 0, "team-checkout");
  flag("dev-search-engine", "web-shop-dev", "search-engine", "string", "enabled", ["classic", "semantic", "hybrid"],
    "hybrid", "classic", "Search backend of the product search", 0, "team-search");
  flag("dev-page-size", "web-shop-dev", "catalog.page-size", "number", "enabled", ["24", "48", "96"], "48", "24",
    "Products per catalog page");
  flag("prod-dark-mode", "web-shop-prod", "dark-mode", "boolean", "enabled", null, "false", "false",
    "Dark theme, rolled out gradually", 0, "team-ux");
  flag("prod-black-friday", "web-shop-prod", "black-friday-banner", "boolean", "enabled", null, "true", "false",
    "Banner of the Black Friday campaign — temporary", -3, "marketing");
  flag("prod-shipping", "web-shop-prod", "shipping-options", "json", "enabled",
    [`{"express":true,"pickup":false}`, `{"express":true,"pickup":true}`], `{"express":true,"pickup":false}`,
    `{"express":true,"pickup":false}`, "Shipping options of the checkout");
  flag("prod-legacy-cart", "web-shop-prod", "legacy-cart", "boolean", "archived", null, "true", "false",
    "Old cart, replaced by the one-page checkout");
  flag("app-onboarding", "mobile-app", "onboarding-v2", "boolean", "enabled", null, "false", "false",
    "New onboarding screens — temporary", 5, "team-mobile");
  flag("app-paywall", "mobile-app", "paywall-variant", "string", "disabled", ["control", "trial-7", "trial-14"],
    "control", "control", "A/B test of the paywall");

  // ── rules ───────────────────────────────────────────────────────────────
  void rule(string id, string flagId, string name, string type, int priority, string variation,
    string[] identifiers = null, int percentage = 0, string attribute = "", string op = "equals", string[] values = null) {
    ports.rules.create(createCommand(t, system, id, RuleInput(flagId, name, "", type, priority, true, variation,
        identifiers, percentage, attribute, op, values)));
    r.rules++;
  }

  rule("dev-checkout-qa", "dev-new-checkout", "QA team", "identifiers", 10, "false", ["qa-1", "qa-2"]);
  rule("dev-search-beta", "dev-search-engine", "Semantic search beta", "attribute", 10, "semantic", null, 0, "plan",
    "in", ["gold", "platinum"]);
  rule("prod-dark-staff", "prod-dark-mode", "Staff", "attribute", 10, "true", null, 0, "email", "endsWith",
    ["@example.com"]);
  rule("prod-dark-rollout", "prod-dark-mode", "25 % rollout", "percentage", 20, "true", null, 25);
  rule("prod-shipping-dach", "prod-shipping", "Pickup in DACH", "attribute", 10, `{"express":true,"pickup":true}`,
    null, 0, "country", "in", ["DE", "AT", "CH"]);
  rule("app-onboarding-new", "app-onboarding", "New app versions", "attribute", 10, "true", null, 0, "appVersion",
    "greaterThan", ["4.1"]);
  rule("app-onboarding-testers", "app-onboarding", "Beta testers", "identifiers", 5, "true", ["ada", "grace", "linus"]);

  // promote the checkout from development to production (disabled there)
  ports.flags.copy(t, FlagId("dev-new-checkout"), InstanceId("web-shop-prod"), system);
  r.flags++;
  r.rules++;

  // ── evaluations (counters) ──────────────────────────────────────────────
  foreach (i; 0 .. 40) {
    auto ctx = EvaluationContext("user-" ~ i.to!string, ["country": i % 3 == 0 ? "DE" : "US",
        "email": i % 10 == 0 ? "staff" ~ i.to!string ~ "@example.com" : "c" ~ i.to!string ~ "@mail.test"]);
    r.evaluations += ports.evaluation.evaluateAll(t, InstanceId("web-shop-prod"), null, ctx, system).length;
  }
  foreach (who; ["ada", "bob", "grace"])
    r.evaluations += ports.evaluation.evaluateAll(t, InstanceId("mobile-app"), null,
      EvaluationContext(who, ["appVersion": "4.0"]), system).length;
  return r;
}
