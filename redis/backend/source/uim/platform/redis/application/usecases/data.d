/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The data of the instances (Operate): cache entries and backups.
///
/// Keys are unique per instance and live in a running instance. A write
/// that exceeds the memory of the instance evicts keys by its maxmemory
/// policy (noeviction: the write fails). Expired keys are gone (lazy expiry;
/// the housekeeping removes them too). Lookups count hits and misses.
/// Only Operate sees keys and values — Read does not.
///
/// A backup of a running instance in a plan with backups is requested,
/// taken (snapshot of the keys) and kept for the retention of the
/// instance; one open backup per instance. Restoring a completed backup
/// replaces the keys of its running instance.
module uim.platform.redis.application.usecases.data;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

/// Take the snapshot of a backup (inside a batch): the keys of the
/// instance that are not expired, with their remaining TTL. The instance
/// records the backup time.
void completeBackup(RdsRepositories repos, ref Backup b, ref ServiceInstance instance, long now, string message = "") {
  auto keys = Json.emptyArray;
  long size;
  long count;
  foreach (e; repos.cacheEntries.findByReference(b.tenantId, "instanceId", instance.id.value)) {
    if (e.isExpiredAt(now))
      continue;
    keys ~= Json([
      "key": Json(e.key), "type": Json(cast(string) e.entryType), "value": Json(e.value),
      "ttl": Json(e.remainingSecondsAt(now))
    ]);
    size += e.sizeBytes;
    count++;
  }
  b.snapshot = keys.toString;
  b.sizeBytes = size;
  b.keyCount = count;
  b.status = BackupStatus.completed;
  b.completedAt = now;
  b.expiresAt = plusDays(now, instance.backupRetentionDays);
  b.message = message.length ? message : "Snapshot of " ~ count.to!string ~ " keys";
  b.updatedAt = now;
  repos.backups.save(b);
  instance.lastBackupAt = now;
  repos.instances.save(instance);
}

/// One key of a backup snapshot.
struct SnapshotKey {
  string key;
  CacheEntryType type;
  string value;
  long ttl; /// remaining seconds at the snapshot (-1 = persistent)
}

/// The keys of a snapshot (tolerant: malformed items are skipped).
SnapshotKey[] snapshotKeys(string snapshot) @trusted {
  SnapshotKey[] keys;
  if (snapshot.strip.length == 0)
    return keys;
  Json j;
  try
    j = parseJsonString(snapshot);
  catch (Exception)
    return keys;
  if (j.type != Json.Type.array)
    return keys;
  foreach (item; j.get!(Json[])) {
    if (item.type != Json.Type.object || "key" !in item || item["key"].type != Json.Type.string)
      continue;
    SnapshotKey k;
    k.key = item["key"].get!string;
    k.type = domainEnumOr!CacheEntryType("type" in item && item["type"].type == Json.Type.string
        ? item["type"].get!string : "", CacheEntryType.string_);
    k.value = "value" in item && item["value"].type == Json.Type.string ? item["value"].get!string : "";
    k.ttl = "ttl" in item && item["ttl"].type == Json.Type.int_ ? item["ttl"].get!long : -1;
    keys ~= k;
  }
  return keys;
}

class ManageBackupsUseCase : ResourceInteractor!(Backup, BackupId, BackupInput), IManageBackups {
  this(RdsRepositories repos, IClock clock, IAuditTrail audit, IRdsUnitOfWork unitOfWork, RdsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRdsRepository!(Backup, BackupId) store() {
    return repos.backups;
  }

  protected override string term() {
    return "backup";
  }

  protected override string eventPrefix() {
    return "backup";
  }

  protected override string writeScope() {
    return operateScope;
  }

  protected override string[] immutableAttributes() {
    return ["instanceId"];
  }

  protected override BackupInput toInput(const Backup e) {
    return BackupInput(e.instanceId.value, e.description);
  }

  protected override void fromInput(TenantId t, ref Backup e, BackupInput i, bool creating, const Caller caller) {
    e.description = i.description.strip;
    if (!creating)
      return;
    auto instance = runningInstanceOf(t, i.instanceId);
    auto plan = planOf(t, instance.planId.value);
    if (plan.backupRetentionDays == 0)
      throw RdsException.ruleViolation("rule.planNoBackups", plan.code);
    e.instanceId = instance.id;
    e.kind = BackupKind.manual;
    e.status = BackupStatus.requested;
  }

  protected override void beforeSave(TenantId t, ref Backup e, bool creating, const string[] changed,
    const Caller caller) {
    if (creating && repos.backups.findByReference(t, "instanceId", e.instanceId.value).any!(b => b.isOpen))
      throw RdsException.ruleViolation("rule.backupOpen", e.instanceId.value);
  }

  protected override Json beforeRemove(TenantId t, const Backup e, const Caller caller) {
    if (e.status == BackupStatus.running)
      throw RdsException.ruleViolation("rule.backupRunning", e.id.value);
    return Json(["instanceId": Json(e.instanceId.value)]);
  }

  Backup setStatus(TenantId t, BackupId id, string status, string message, const Caller caller) {
    caller.require(operateScope);
    auto e = get(t, id, caller);
    auto to = parseDomainEnum!BackupStatus(status, "status");
    if (e.status == to)
      return e;
    requireTransition(e.status, to, "backup", id.value);
    auto from = e.status;
    auto at = now;
    if (to == BackupStatus.completed) {
      auto instance = instanceOf(t, e.instanceId.value);
      batch(() { completeBackup(repos, e, instance, at, message.strip); });
    } else {
      e.status = to;
      if (message.strip.length)
        e.message = message.strip;
      stampUpdated(e, caller.user, at);
      repos.backups.save(e);
    }
    emit("backup." ~ cast(string) to, t, caller.user, id.value, Json([
        "from": Json(cast(string) from), "to": Json(cast(string) to), "keys": Json(e.keyCount)
      ]));
    return e;
  }

  Backup restore(TenantId t, BackupId id, const Caller caller) {
    caller.require(operateScope);
    auto b = get(t, id, caller);
    auto at = now;
    if (!b.isCompleted || b.isExpiredAt(at))
      throw RdsException.ruleViolation("rule.backupNotRestorable", id.value, cast(string) b.status);
    auto instance = runningInstanceOf(t, b.instanceId.value);
    auto keys = snapshotKeys(b.snapshot);
    long size;
    foreach (k; keys)
      size += k.key.length + k.value.length + keyOverheadBytes;
    if (size > instance.memoryBytes)
      throw RdsException.ruleViolation("rule.outOfMemory", instance.name, cast(string) instance.maxMemoryPolicy);
    long restored;
    batch(() {
      repos.cacheEntries.removeByReference(t, "instanceId", instance.id.value);
      foreach (k; keys) {
        CacheEntry e;
        stampCreated!(CacheEntry, CacheEntryId)(e, t, caller.user, newResourceId(), nextTime);
        e.instanceId = instance.id;
        e.key = k.key;
        e.entryType = k.type;
        e.value = k.value;
        if (k.ttl > 0) {
          e.ttlSeconds = k.ttl;
          e.expiresAt = plusSeconds(at, k.ttl);
        }
        repos.cacheEntries.save(e);
        restored++;
      }
      b.restoredAt = at;
      stampUpdated(b, caller.user, at);
      repos.backups.save(b);
    });
    emit("backup.restored", t, caller.user, id.value, Json([
        "instanceId": Json(instance.id.value), "keys": Json(restored)
      ]));
    return b;
  }
}

class ManageCacheEntriesUseCase : ResourceInteractor!(CacheEntry, CacheEntryId, CacheEntryInput), IManageCacheEntries {
  this(RdsRepositories repos, IClock clock, IAuditTrail audit, IRdsUnitOfWork unitOfWork, RdsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRdsRepository!(CacheEntry, CacheEntryId) store() {
    return repos.cacheEntries;
  }

  protected override string term() {
    return "cacheEntry";
  }

  protected override string eventPrefix() {
    return "cacheEntry";
  }

  protected override string writeScope() {
    return operateScope;
  }

  protected override string[] immutableAttributes() {
    return ["instanceId", "key"];
  }

  /// Keys and values are data: Operate only; expired keys are gone.
  protected override bool visible(const CacheEntry e, const Caller caller) {
    return caller.has(operateScope) && !e.isExpiredAt(now);
  }

  /// Writes need a running instance.
  protected override void authorizeWrite(TenantId t, const CacheEntry e, const Caller caller) {
    caller.require(operateScope);
    runningInstanceOf(t, e.instanceId.value);
  }

  protected override CacheEntryInput toInput(const CacheEntry e) {
    return CacheEntryInput(e.instanceId.value, e.key, cast(string) e.entryType, e.value, e.ttlSeconds);
  }

  protected override void fromInput(TenantId t, ref CacheEntry e, CacheEntryInput i, bool creating,
    const Caller caller) {
    if (creating) {
      e.instanceId = instanceOf(t, i.instanceId).id;
      e.key = i.key;
    }
    e.entryType = parseDomainEnumOr!CacheEntryType(i.entryType, CacheEntryType.string_, "entryType");
    e.value = i.value;
    // a new TTL starts now; an unchanged one keeps its expiry
    if (creating || i.ttlSeconds != e.ttlSeconds) {
      e.ttlSeconds = i.ttlSeconds;
      e.expiresAt = i.ttlSeconds > 0 ? plusSeconds(now, i.ttlSeconds) : 0;
    }
  }

  protected override void beforeSave(TenantId t, ref CacheEntry e, bool creating, const string[] changed,
    const Caller caller) {
    auto at = now;
    auto instance = instanceOf(t, e.instanceId.value);
    CacheEntry[] others, expired;
    foreach (o; repos.cacheEntries.findByReference(t, "instanceId", instance.id.value)) {
      if (o.id == e.id)
        continue;
      if (o.isExpiredAt(at))
        expired ~= o;
      else if (o.key == e.key)
        throw RdsException.conflict("rule.keyExists", e.key, instance.name);
      else
        others ~= o;
    }
    auto evicted = selectEvictions(others, e.sizeBytes, instance.memoryBytes, instance.maxMemoryPolicy, e.key,
      instance.name);
    if (expired.length == 0 && evicted.length == 0)
      return;
    batch(() {
      foreach (x; expired)
        repos.cacheEntries.removeById(t, x.id);
      foreach (x; evicted)
        repos.cacheEntries.removeById(t, x.id);
      instance.expiredKeys += expired.length;
      instance.evictedKeys += evicted.length;
      repos.instances.save(instance);
    });
    if (evicted.length)
      emit("cacheEntry.evicted", t, caller.user, instance.id.value, Json([
          "keys": Json(evicted.length), "policy": Json(cast(string) instance.maxMemoryPolicy)
        ]));
  }

  CacheEntry lookup(TenantId t, InstanceId instanceId, string key, const Caller caller) {
    caller.require(operateScope);
    auto instance = runningInstanceOf(t, instanceId.value);
    auto at = now;
    CacheEntry found;
    foreach (e; repos.cacheEntries.findByReference(t, "instanceId", instance.id.value))
      if (e.key == key && !e.isExpiredAt(at))
        found = e;
    batch(() {
      if (found.isNull)
        instance.misses++;
      else {
        instance.hits++;
        found.hits++;
        found.lastAccessedAt = at;
        repos.cacheEntries.save(found);
      }
      repos.instances.save(instance);
    });
    if (found.isNull)
      throw RdsException.notFound("cacheEntry", key);
    return found;
  }
}

///
unittest {
  auto keys = snapshotKeys(`[{"key":"a","type":"hash","value":"{}","ttl":5},{"nokey":1},{"key":"b"}]`);
  assert(keys.length == 2 && keys[0].type == CacheEntryType.hash && keys[0].ttl == 5 && keys[1].ttl == -1);
  assert(snapshotKeys("").length == 0 && snapshotKeys("garbage").length == 0);
}
