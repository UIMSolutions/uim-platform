/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant: a catalog of four plans (one
/// deprecated), four instances on different hyperscalers (two active, one
/// stopped, one still provisioning), bindings of applications (one
/// revoked), an allow list with a denied lab network, keys of every data
/// type with lookups, and a completed backup — created through the driving
/// ports, so every business rule and status change applies.
module uim.platform.alert_notification.application.services.demo_data;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(AnsPorts ports, TenantId t, UserId actor) {
  auto system = Caller.system(actor.value);
  if (ports.plans.list(t, system).length > 0 || ports.instances.list(t, system).length > 0)
    throw AnsException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;

  // ── catalog ─────────────────────────────────────────────────────────────
  void plan(string id, string name, string code, string tier, string[] hyperscalers, long memoryMb,
    long connections, long bindings, bool ha, bool persistence, long retention, string status = "available") {
    ports.plans.create(createCommand(t, system, id, PlanInput(name, "", code, tier, status, hyperscalers, memoryMb,
        connections, bindings, ha, persistence, retention)));
    r.plans++;
  }

  plan("trial", "Trial", "TRIAL", "free", ["aws", "azure", "gcp"], 32, 30, 2, false, false, 0);
  plan("standard-1g", "Standard 1 GB", "STD-1G", "standard", ["aws", "azure", "gcp", "alicloud"], 1024, 1000, 20,
    false, true, 7);
  plan("premium-8g", "Premium 8 GB", "PREM-8G", "premium", ["aws", "azure", "gcp"], 8192, 10_000, 100, true, true, 35);
  plan("basic-256m", "Basic 256 MB (old)", "BASIC-256M", "basic", ["aws"], 256, 256, 5, false, false, 1, "deprecated");

  // ── instances ───────────────────────────────────────────────────────────
  void instance(string id, string name, string description, string planId, string hyperscaler, string region,
    long memoryMb, string policy, string persistence, bool ha, bool backups) {
    InstanceInput i;
    i.name = name;
    i.description = description;
    i.planId = planId;
    i.hyperscaler = hyperscaler;
    i.region = region;
    i.memoryMb = memoryMb;
    i.maxMemoryPolicy = policy;
    i.persistenceMode = persistence;
    i.haEnabled = ha;
    i.backupEnabled = backups;
    i.backupRetentionDays = 7;
    ports.instances.create(createCommand(t, system, id, i));
    r.instances++;
  }

  instance("session-store", "session-store", "HTTP sessions of the shop", "premium-8g", "aws", "eu10", 2048,
    "volatile-lru", "rdb-aof", true, true);
  instance("product-cache", "product-cache", "Product catalog cache", "standard-1g", "azure", "westeurope", 512,
    "allkeys-lfu", "none", false, false);
  instance("analytics", "analytics", "Leaderboards of the analytics team", "standard-1g", "gcp", "europe-west3", 256,
    "noeviction", "rdb", false, false);
  instance("edge-cache", "edge-cache", "Edge cache in the US", "trial", "aws", "us10", 0, "allkeys-lru", "none", false,
    false);
  foreach (id; ["session-store", "product-cache", "analytics"])
    ports.instances.setStatus(t, InstanceId(id), "active", "Provisioned", system);
  ports.instances.setStatus(t, InstanceId("analytics"), "stopped", "Paused outside business hours", system);

  // ── connectivity ────────────────────────────────────────────────────────
  void binding(string id, string instance, string name, string app, string expires = "") {
    ports.bindings.create(createCommand(t, system, id, BindingInput(instance, name, app, "", expires)));
    r.bindings++;
  }

  binding("shop-web", "session-store", "shop-web", "Shop storefront");
  binding("shop-checkout", "session-store", "shop-checkout", "Checkout service",
    isoDateText(plusDays(nowStdTime(), 5)));
  binding("catalog-api", "product-cache", "catalog-api", "Catalog API");
  binding("old-importer", "product-cache", "old-importer", "Legacy importer");
  ports.bindings.revoke(t, BindingId("old-importer"), system);

  void rule(string id, string instance, string cidr, string action, long priority, string description) {
    ports.accessRules.create(createCommand(t, system, id, AccessRuleInput(instance, cidr, action, priority,
        description, "active")));
    r.accessRules++;
  }

  rule("corp-network", "session-store", "10.0.0.0/8", "allow", 100, "Corporate network");
  rule("lab-network", "session-store", "10.66.0.0/16", "deny", 50, "Lab network (untrusted)");
  rule("cf-egress", "session-store", "203.0.113.0/24", "allow", 100, "Cloud Foundry egress");
  rule("office-v6", "product-cache", "2001:db8::/32", "allow", 100, "Office (IPv6)");

  // ── data ────────────────────────────────────────────────────────────────
  void key(string instance, string key, string type, string value, long ttl = 0) {
    ports.cacheEntries.create(createCommand(t, system, "", CacheEntryInput(instance, key, type, value, ttl)));
    r.cacheEntries++;
  }

  key("session-store", "session:7f3a", "hash", `{"user":"ada","cart":"3 items","locale":"de-DE"}`, 1800);
  key("session-store", "session:91bc", "hash", `{"user":"bob","cart":"empty","locale":"en-US"}`, 1800);
  key("session-store", "rate:ada", "string", "17", 60);
  key("product-cache", "product:MAT-100", "string", `{"name":"Pallet rack 2.5 m","price":189.9}`);
  key("product-cache", "product:MAT-200", "string", `{"name":"Shelf board","price":12.5}`);
  key("product-cache", "category:racks", "set", `["MAT-100","MAT-101","MAT-102"]`);
  key("product-cache", "recent:views", "list", `["MAT-100","MAT-200","MAT-100"]`);
  key("product-cache", "events:orders", "stream", `[{"id":"1-0","order":"4711"},{"id":"2-0","order":"4712"}]`);
  // the leaderboard needs a running instance
  ports.instances.setStatus(t, InstanceId("analytics"), "active", "Leaderboard refresh", system);
  key("analytics", "leaderboard:2026", "zset", `{"ada":4200,"bob":3100,"cyd":2950}`);
  ports.instances.setStatus(t, InstanceId("analytics"), "stopped", "Paused outside business hours", system);
  foreach (k; ["product:MAT-100", "product:MAT-100", "product:MAT-200", "category:racks"])
    ports.cacheEntries.lookup(t, InstanceId("product-cache"), k, system);
  try
    ports.cacheEntries.lookup(t, InstanceId("product-cache"), "product:MAT-999", system);
  catch (AlertNotificationException) {
  } // a miss

  ports.backups.create(createCommand(t, system, "session-nightly", BackupInput("session-store", "Before the release")));
  ports.backups.setStatus(t, BackupId("session-nightly"), "running", "", system);
  ports.backups.setStatus(t, BackupId("session-nightly"), "completed", "", system);
  r.backups++;
  return r;
}
