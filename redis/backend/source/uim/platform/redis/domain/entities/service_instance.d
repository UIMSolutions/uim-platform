/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A Redis service instance of a plan on one hyperscaler and region, with
/// its configuration (memory, connections, version, eviction policy,
/// persistence, TLS, high availability, backup schedule), its endpoint and
/// its usage counters (hits, misses, evicted and expired keys).
///
/// The size and features stay within the plan. The status network is in
/// domain.services.transitions; data and bindings need a running instance.
module uim.platform.redis.domain.entities.service_instance;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

enum long maxTimeoutSeconds = 86_400;
enum long maxBackupIntervalHours = 168;

struct ServiceInstance {
  mixin TenantEntity!InstanceId;

  string name; /// DNS label, unique per tenant ("cache-eu10")
  string description;
  PlanId planId;
  Hyperscaler hyperscaler = Hyperscaler.aws;
  string region; /// "eu10", "us-east-1"
  RedisVersion redisVersion = RedisVersion.v7_2;
  InstanceStatus status = InstanceStatus.provisioning;
  string statusMessage; /// last message of a status change
  long memoryMb; /// maxmemory (at most the plan's)
  long maxConnections;
  bool haEnabled;
  bool tlsEnabled = true;
  PersistenceMode persistenceMode = PersistenceMode.none;
  MaxMemoryPolicy maxMemoryPolicy = MaxMemoryPolicy.volatileLru;
  long timeoutSeconds; /// idle client timeout (0 = never)
  bool notifyKeyspaceEvents;
  bool backupEnabled;
  long backupIntervalHours = 24;
  long backupRetentionDays = 7;
  string host; /// endpoint, assigned at creation
  long provisionedAt; /// first time active
  long lastBackupAt; /// last completed backup
  // usage counters
  long hits;
  long misses;
  long evictedKeys;
  long expiredKeys;

  /// Clients can connect and data can change.
  bool isRunning() const {
    return status == InstanceStatus.active || status == InstanceStatus.updating;
  }

  /// The configuration may change (not while an operation runs or after deletion).
  bool isChangeable() const {
    return status == InstanceStatus.active || status == InstanceStatus.stopped || status == InstanceStatus.failed;
  }

  /// provisioning, updating and deleting finish asynchronously (housekeeping).
  bool isPending() const {
    return status == InstanceStatus.provisioning || status == InstanceStatus.updating
      || status == InstanceStatus.deleting;
  }

  bool isDeleted() const {
    return status == InstanceStatus.deleted;
  }

  long memoryBytes() const {
    return memoryMb * 1024 * 1024;
  }

  ushort port() const {
    return tlsEnabled ? redisTlsPort : redisPort;
  }

  /// Hits per lookups in percent (0 without lookups).
  long hitRatePercent() const {
    auto lookups = hits + misses;
    return lookups > 0 ? hits * 100 / lookups : 0;
  }

  /// Move along the status network (throws ruleViolation); the first
  /// activation records the provisioning time. message "" keeps the last one.
  void moveTo(InstanceStatus to, long now, string message = "") {
    requireTransition(status, to, "instance", name.length ? name : id.value);
    status = to;
    if (to == InstanceStatus.active && provisionedAt == 0)
      provisionedAt = now;
    statusMessage = message.strip; // a status change replaces the note (none: cleared)
  }

  void validate() const {
    requireId(id.value, "instanceId");
    requireDnsLabel(name);
    requireMaxLength(description, 2000, "description");
    requireMaxLength(statusMessage, 500, "statusMessage");
    if (planId.isNull)
      throw RdsException.invalid("error.required", "@field.planId");
    requireRegion(region);
    requireRange(memoryMb, 1, maxPlanMemoryMb, "memoryMb");
    requireRange(maxConnections, 1, maxPlanConnections, "maxConnections");
    requireRange(timeoutSeconds, 0, maxTimeoutSeconds, "timeoutSeconds");
    requireRange(backupIntervalHours, 1, maxBackupIntervalHours, "backupIntervalHours");
    requireRange(backupRetentionDays, 1, maxBackupRetentionDays, "backupRetentionDays");
  }

  /// The configuration fits the plan: hyperscaler, size, features.
  void requireWithin(const ServicePlan plan) const {
    if (!plan.offers(hyperscaler))
      throw RdsException.ruleViolation("rule.planHyperscaler", plan.code, cast(string) hyperscaler);
    if (memoryMb > plan.memoryMb)
      throw RdsException.ruleViolation("rule.planMemory", memoryMb.to!string, plan.code, plan.memoryMb.to!string);
    if (maxConnections > plan.maxConnections)
      throw RdsException.ruleViolation("rule.planConnections", maxConnections.to!string, plan.code,
        plan.maxConnections.to!string);
    if (haEnabled && !plan.haSupported)
      throw RdsException.ruleViolation("rule.planNoHa", plan.code);
    if (persistenceMode != PersistenceMode.none && !plan.persistenceSupported)
      throw RdsException.ruleViolation("rule.planNoPersistence", plan.code);
    if (backupEnabled && plan.backupRetentionDays == 0)
      throw RdsException.ruleViolation("rule.planNoBackups", plan.code);
    if (backupEnabled && backupRetentionDays > plan.backupRetentionDays)
      throw RdsException.ruleViolation("rule.planRetention", plan.code, plan.backupRetentionDays.to!string);
  }
}

/// The endpoint of a new instance ("cache-eu10.a1b2c3.eu10.redis.aws.example").
string instanceHost(string name, string id, string region, Hyperscaler h) {
  // a generated id makes the host unique; a readable id equal to the name adds nothing
  auto suffix = id == name ? "" : (id.length > 6 ? id[$ - 6 .. $] : id).toLower ~ ".";
  return name ~ "." ~ suffix ~ region ~ ".redis." ~ cast(string) h ~ ".example";
}

/// Versions only move forward.
void requireNoDowngrade(RedisVersion from, RedisVersion to) {
  import std.traits : EnumMembers;

  size_t rank(RedisVersion v) {
    foreach (i, m; [EnumMembers!RedisVersion])
      if (m == v)
        return i;
    return 0;
  }

  if (rank(to) < rank(from))
    throw RdsException.ruleViolation("rule.versionDowngrade", cast(string) from, cast(string) to);
}

///
unittest {
  ServiceInstance i;
  i.id = InstanceId("i1");
  i.name = "cache-eu10";
  i.planId = PlanId("std");
  i.region = "eu10";
  i.memoryMb = 512;
  i.maxConnections = 100;
  i.validate();
  assert(!i.isRunning && i.isPending && i.port == redisTlsPort);
  i.name = "Cache";
  assert(failsWith(RdsErrorKind.invalid, () { i.validate(); }));
  i.name = "cache";

  ServicePlan p;
  p.code = "STD";
  p.hyperscalers = ["aws"];
  p.memoryMb = 1024;
  p.maxConnections = 1000;
  i.requireWithin(p);
  i.memoryMb = 2048;
  assert(failsWith(RdsErrorKind.ruleViolation, () { i.requireWithin(p); }));
  i.memoryMb = 512;
  i.haEnabled = true;
  assert(failsWith(RdsErrorKind.ruleViolation, () { i.requireWithin(p); }));
  i.haEnabled = false;
  i.hyperscaler = Hyperscaler.gcp;
  assert(failsWith(RdsErrorKind.ruleViolation, () { i.requireWithin(p); }));

  i.moveTo(InstanceStatus.active, 42, "Provisioned");
  assert(i.isRunning && i.provisionedAt == 42 && i.statusMessage == "Provisioned");
  i.moveTo(InstanceStatus.stopped, 50);
  i.moveTo(InstanceStatus.active, 60);
  assert(i.provisionedAt == 42 && i.statusMessage == "", "a status change without a note clears the old one");
  assert(failsWith(RdsErrorKind.ruleViolation, () { i.moveTo(InstanceStatus.provisioning, 70); }));
  i.hits = 3;
  i.misses = 1;
  assert(i.hitRatePercent == 75);
  assert(instanceHost("cache", "abcdef123456", "eu10", Hyperscaler.aws) == "cache.123456.eu10.redis.aws.example");
  assert(instanceHost("cache", "cache", "eu10", Hyperscaler.gcp) == "cache.eu10.redis.gcp.example");
  requireNoDowngrade(RedisVersion.v6_2, RedisVersion.v7_2);
  assert(failsWith(RdsErrorKind.ruleViolation, () { requireNoDowngrade(RedisVersion.v7_2, RedisVersion.v7_0); }));
}
