/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Service instances (Provision; start, stop and finishing operations:
/// Operate).
///
/// A new instance of an available plan starts provisioning; the
/// housekeeping (the broker) activates it. Its configuration stays within
/// the plan; names are unique among the instances that are not deleted,
/// and name, hyperscaler and region are fixed. Changing the size, version,
/// persistence, TLS, HA or plan of an active instance updates it
/// (status updating until the broker is done); the memory cannot shrink
/// below the keys stored. Deprovisioning (deleting) needs all bindings
/// revoked; removing the record needs a stopped, failed or deleted
/// instance and removes its keys, access rules, backups and bindings.
module uim.platform.redis.application.usecases.instances;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

/// Changes of an active instance that the broker has to apply.
private enum string[] updatingAttributes = [
    "planId", "redisVersion", "memoryMb", "maxConnections", "haEnabled", "tlsEnabled", "persistenceMode"
  ];

/// Memory used by the keys of an instance that are not expired.
long usedMemoryBytes(RdsRepositories repos, TenantId t, InstanceId instance, long now) {
  long used;
  foreach (e; repos.cacheEntries.findByReference(t, "instanceId", instance.value))
    if (!e.isExpiredAt(now))
      used += e.sizeBytes;
  return used;
}

/// Remove the data of an instance (keys, access rules, backups, bindings);
/// returns the counts (audit data).
Json removeInstanceData(RdsRepositories repos, TenantId t, InstanceId instance) {
  auto id = instance.value;
  return Json([
    "cacheEntries": Json(repos.cacheEntries.removeByReference(t, "instanceId", id)),
    "accessRules": Json(repos.accessRules.removeByReference(t, "instanceId", id)),
    "backups": Json(repos.backups.removeByReference(t, "instanceId", id)),
    "bindings": Json(repos.bindings.removeByReference(t, "instanceId", id))
  ]);
}

class ManageInstancesUseCase : ResourceInteractor!(ServiceInstance, InstanceId, InstanceInput), IManageInstances {
  this(RdsRepositories repos, IClock clock, IAuditTrail audit, IRdsUnitOfWork unitOfWork, RdsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRdsRepository!(ServiceInstance, InstanceId) store() {
    return repos.instances;
  }

  protected override string term() {
    return "instance";
  }

  protected override string eventPrefix() {
    return "instance";
  }

  protected override string writeScope() {
    return provisionScope;
  }

  protected override string[] immutableAttributes() {
    return ["name", "hyperscaler", "region"];
  }

  protected override InstanceInput toInput(const ServiceInstance e) {
    return InstanceInput(e.name, e.description, e.planId.value, cast(string) e.hyperscaler, e.region,
      cast(string) e.redisVersion, e.memoryMb, e.maxConnections, e.haEnabled, e.tlsEnabled,
      cast(string) e.persistenceMode, cast(string) e.maxMemoryPolicy, e.timeoutSeconds, e.notifyKeyspaceEvents,
      e.backupEnabled, e.backupIntervalHours, e.backupRetentionDays);
  }

  protected override void fromInput(TenantId t, ref ServiceInstance e, InstanceInput i, bool creating,
    const Caller caller) {
    auto plan = planOf(t, i.planId);
    if (!plan.isAvailable && plan.id != e.planId)
      throw RdsException.ruleViolation("rule.planDeprecated", plan.code);
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.planId = plan.id;
    e.hyperscaler = parseDomainEnum!Hyperscaler(i.hyperscaler, "hyperscaler");
    e.region = i.region.strip.toLower;
    auto redisVersion = parseDomainEnumOr!RedisVersion(i.redisVersion, RedisVersion.v7_2, "redisVersion");
    if (!creating)
      requireNoDowngrade(e.redisVersion, redisVersion);
    e.redisVersion = redisVersion;
    e.memoryMb = i.memoryMb > 0 ? i.memoryMb : plan.memoryMb;
    e.maxConnections = i.maxConnections > 0 ? i.maxConnections : plan.maxConnections;
    e.haEnabled = i.haEnabled;
    e.tlsEnabled = i.tlsEnabled;
    e.persistenceMode = parseDomainEnumOr!PersistenceMode(i.persistenceMode, PersistenceMode.none, "persistenceMode");
    e.maxMemoryPolicy = parseDomainEnumOr!MaxMemoryPolicy(i.maxMemoryPolicy, MaxMemoryPolicy.volatileLru,
      "maxMemoryPolicy");
    e.timeoutSeconds = i.timeoutSeconds;
    e.notifyKeyspaceEvents = i.notifyKeyspaceEvents;
    e.backupEnabled = i.backupEnabled;
    e.backupIntervalHours = i.backupIntervalHours;
    e.backupRetentionDays = i.backupRetentionDays;
    if (creating) {
      e.status = InstanceStatus.provisioning;
      e.statusMessage = "";
      e.host = isValidDnsLabel(e.name) && isValidRegion(e.region)
        ? instanceHost(e.name, e.id.value, e.region, e.hyperscaler) : "";
    }
  }

  protected override void beforeSave(TenantId t, ref ServiceInstance e, bool creating, const string[] changed,
    const Caller caller) {
    e.requireWithin(planOf(t, e.planId.value));
    requireUniqueName(repos.instances.findAll(t).filter!(x => !x.isDeleted).array, e, "instance");
    if (creating || changed.length == 0)
      return;
    if (!e.isChangeable)
      throw RdsException.ruleViolation("rule.instanceBusy", e.name, cast(string) e.status);
    if (changed.canFind("memoryMb")) {
      auto used = usedMemoryBytes(repos, t, e.id, now);
      if (used > e.memoryBytes)
        throw RdsException.ruleViolation("rule.memoryInUse", e.name, (used / 1024).to!string);
    }
    auto applied = changed.filter!(c => updatingAttributes.canFind(c)).array;
    if (e.status == InstanceStatus.active && applied.length) {
      e.moveTo(InstanceStatus.updating, now, "Applying " ~ applied.map!apiName.join(", "));
      emit("instance.updating", t, caller.user, e.id.value, Json(["fields": Json(applied.map!apiName.join(","))]));
    }
  }

  protected override Json beforeRemove(TenantId t, const ServiceInstance e, const Caller caller) {
    if (e.status != InstanceStatus.stopped && e.status != InstanceStatus.failed && !e.isDeleted)
      throw RdsException.ruleViolation("rule.instanceNotRemovable", e.name, cast(string) e.status);
    requireNoActiveBindings(t, e);
    return removeInstanceData(repos, t, e.id);
  }

  protected void requireNoActiveBindings(TenantId t, const ServiceInstance e) {
    auto active = repos.bindings.findByReference(t, "instanceId", e.id.value)
      .count!(b => b.status == BindingStatus.active);
    if (active > 0)
      throw RdsException.ruleViolation("rule.instanceHasBindings", e.name, active.to!string);
  }

  ServiceInstance setStatus(TenantId t, InstanceId id, string status, string message, const Caller caller) {
    auto to = parseDomainEnum!InstanceStatus(status, "status");
    caller.require(statusChangeScope(to));
    auto e = get(t, id, caller);
    if (e.status == to)
      return e;
    if (to == InstanceStatus.deleting)
      requireNoActiveBindings(t, e);
    auto from = e.status;
    auto at = now;
    e.moveTo(to, at, message);
    stampUpdated(e, caller.user, at);
    repos.instances.save(e);
    emit("instance." ~ cast(string) to, t, caller.user, id.value, Json([
        "from": Json(cast(string) from), "to": Json(cast(string) to)
      ]));
    return e;
  }

  FlushResult flush(TenantId t, InstanceId id, const Caller caller) {
    caller.require(provisionScope);
    auto e = runningInstanceOf(t, id.value);
    FlushResult r;
    batch(() { r.entries = repos.cacheEntries.removeByReference(t, "instanceId", e.id.value); });
    emit("instance.flushed", t, caller.user, id.value, Json(["entries": Json(r.entries)]));
    return r;
  }
}
