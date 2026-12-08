/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive,
/// so "allkeys-lru" and "allkeysLru" name the same policy).
module uim.platform.redis.domain.enumerations.redis;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

/// Size class of a service plan.
enum PlanTier : string {
  free = "free",
  basic = "basic",
  standard = "standard",
  premium = "premium"
}

/// Only available plans take new instances; deprecated plans keep theirs.
enum PlanStatus : string {
  available = "available",
  deprecated_ = "deprecated"
}

/// Infrastructure provider of an instance (Redis on SAP BTP, hyperscaler option).
enum Hyperscaler : string {
  aws = "aws",
  azure = "azure",
  gcp = "gcp",
  alicloud = "alicloud"
}

/// Redis engine versions; an instance can be upgraded, never downgraded.
enum RedisVersion : string {
  v6_2 = "6.2",
  v7_0 = "7.0",
  v7_2 = "7.2"
}

/// provisioning → active | failed;  active → updating | stopped | deleting;
/// updating → active | failed;  stopped → active | deleting;
/// failed → provisioning | deleting;  deleting → deleted.
enum InstanceStatus : string {
  provisioning = "provisioning",
  active = "active",
  updating = "updating",
  stopped = "stopped",
  failed = "failed",
  deleting = "deleting",
  deleted = "deleted"
}

/// What Redis does when maxmemory is reached (see domain.services.eviction).
enum MaxMemoryPolicy : string {
  noeviction = "noeviction",
  allkeysLru = "allkeys-lru",
  volatileLru = "volatile-lru",
  allkeysLfu = "allkeys-lfu",
  volatileLfu = "volatile-lfu",
  allkeysRandom = "allkeys-random",
  volatileRandom = "volatile-random",
  volatileTtl = "volatile-ttl"
}

/// Durability of an instance (none: pure cache).
enum PersistenceMode : string {
  none = "none",
  rdb = "rdb",
  aof = "aof",
  rdbAof = "rdb-aof"
}

/// A binding hands credentials to an application until it is revoked.
enum BindingStatus : string {
  active = "active",
  revoked = "revoked"
}

/// Access rule outcome for matching client addresses.
enum AccessAction : string {
  allow = "allow",
  deny = "deny"
}

enum RuleStatus : string {
  active = "active",
  inactive = "inactive"
}

enum BackupKind : string {
  manual = "manual",
  scheduled = "scheduled"
}

/// requested → running | failed;  running → completed | failed.
enum BackupStatus : string {
  requested = "requested",
  running = "running",
  completed = "completed",
  failed = "failed"
}

/// Redis data types of a cache entry (the value is stored as text: plain
/// for strings, JSON for the structured types).
enum CacheEntryType : string {
  string_ = "string",
  hash = "hash",
  list = "list",
  set = "set",
  zset = "zset",
  stream = "stream"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens
  administration = "administration", /// users, roles, log purge
  catalog = "catalog", /// service plans
  provisioning = "provisioning", /// instances, access rules
  connectivity = "connectivity", /// bindings and their credentials
  data = "data", /// cache entries and backups
  system = "system" /// start, demo content, housekeeping
}

/// Default port of Redis without / with TLS.
enum ushort redisPort = 6379;
enum ushort redisTlsPort = 6380;
