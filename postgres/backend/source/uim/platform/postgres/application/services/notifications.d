/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Computes the notifications of the header (INotifications):
///
///   instanceFailed   an instance has failed (high)
///   backupFailed     the last backup of an instance failed (high)
///   extensionFailed  an extension has failed (high)
///   backupsOverdue   backups more than a day late (medium)
///   unprotectedInstances  active instances without an enabled backup (medium)
///   bindingsExpiring bindings that expire within the next days (medium)
///   quota            80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant  a registered tenant is suspended (Admin of the provider; low)
///   change           configuration and operation changes of others (24 h)
///   lockedUser       a locked account (Admin; high)
///   failedLogins     three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same state, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.postgres.application.services.notifications;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected PostgresRepositories repos;
  protected IClock clock;
  protected PostgresPolicy policy;

  this(PostgresRepositories repos, IClock clock, PostgresPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  Notification[] list(TenantId t, const Caller caller, string language) {
    caller.require(readScope);
    auto now = clock.now;
    Notification[] items;
    string text(string key, const string[] args...) {
      return renderMessage(language, key, args);
    }

    void attention(string kind, NotificationPriority priority, string id, string name, string detail, long at, string type) {
      items ~= Notification(kind ~ ":" ~ id ~ ":" ~ at.to!string, kind, priority, text("notification." ~ kind, name),
        text("notification." ~ kind ~ "Text", detail).strip, at, type, id);
    }
    void summary(string kind, size_t n, long at, string type) {
      if (n)
        items ~= Notification(kind ~ ":" ~ n.to!string ~ ":" ~ at.to!string, kind, NotificationPriority.medium,
          text("notification." ~ kind, n.to!string), text("notification." ~ kind ~ "Text"), at, type, "");
    }

    // ── instances, backups, extensions, bindings ──────────────────────────
    string[string] instances; /// id → name
    foreach (i; repos.instances.findAll(t))
      instances[i.id.value] = i.name;
    string instanceName(string id) {
      return instances.get(id, id);
    }

    bool[string] backedUp;
    size_t overdue;
    long firstOverdue = long.max;
    foreach (b; repos.backupPolicies.findAll(t)) {
      if (b.isEnabled)
        backedUp[b.instanceId.value] = true;
      if (b.status == BackupStatus.failed)
        attention("backupFailed", NotificationPriority.high, b.id.value, instanceName(b.instanceId.value), b.lastError,
          b.updatedAt.toStdTime, "backupPolicy");
      if (b.isOverdue(now)) {
        overdue++;
        firstOverdue = min(firstOverdue, b.nextBackupAt);
      }
    }
    summary("backupsOverdue", overdue, firstOverdue, "backupPolicy");
    size_t unprotected;
    long lastUnprotected;
    foreach (i; repos.instances.findAll(t)) {
      if (i.status == InstanceStatus.failed)
        attention("instanceFailed", NotificationPriority.high, i.id.value, i.name, i.region, i.updatedAt.toStdTime, "instance");
      if (i.isActive && i.id.value !in backedUp) {
        unprotected++;
        lastUnprotected = max(lastUnprotected, i.provisionedAt);
      }
    }
    summary("unprotectedInstances", unprotected, lastUnprotected, "instance");
    foreach (x; repos.extensions.findAll(t))
      if (x.status == ExtensionStatus.failed)
        attention("extensionFailed", NotificationPriority.high, x.id.value, x.extensionName,
          instanceName(x.instanceId.value), x.updatedAt.toStdTime, "extension");
    size_t expiring;
    long lastExpiring;
    foreach (b; repos.bindings.findAll(t))
      if (b.isExpiring(now)) {
        expiring++;
        lastExpiring = max(lastExpiring, b.updatedAt.toStdTime);
      }
    summary("bindingsExpiring", expiring, lastExpiring, "binding");

    // ── recent changes of others ──────────────────────────────────────────
    size_t changes;
    foreach (e; repos.logs.findSince(t, plusDays(now, -1))) {
      if (changes >= maxChangeNotifications)
        break;
      if ((e.category != LogCategory.configuration && e.category != LogCategory.operation) || e.createdBy == caller.user)
        continue;
      if (e.createdBy.value == systemActor && e.eventType.endsWith(".created"))
        continue; // set-up of the tenant (default plans)
      auto key = "change." ~ e.eventType;
      if (catalogText(language, key) == key)
        continue; // not a reported change
      auto details = jsonOrUndefined(e.details);
      auto name = e.subject, instanceId = "";
      if (details.isObject) {
        if (textField(details, "name").length)
          name = textField(details, "name");
        instanceId = textField(details, "instanceId");
      }
      if (instanceId in instances && instances[instanceId] != name)
        name ~= " (" ~ instances[instanceId] ~ ")";
      // where to look: the resource itself, else its instance
      string targetType, targetId;
      if (!e.eventType.endsWith(".deleted")) {
        targetType = e.eventType[0 .. max(0, e.eventType.indexOf('.'))];
        targetId = e.subject;
      } else if (instanceId in instances) {
        targetType = "instance";
        targetId = instanceId;
      }
      items ~= Notification("change:" ~ e.id.value, "change", NotificationPriority.low,
        text("notification.change", catalogText(language, key), name),
        text("notification.changeText", e.createdBy.value),
        e.createdAt.toStdTime, targetType, targetId);
      changes++;
    }

    // ── administration ────────────────────────────────────────────────────
    if (caller.has(adminScope)) {
      auto provider = TenantId(policy.providerTenant);
      if (t != provider) {
        auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
        if (!entry.isNull) {
          auto q = entry.quota;
          void quota(string what, long limit, long used) {
            if (TenantQuota.nearlyExhausted(limit, used))
              items ~= Notification("quota:" ~ what ~ ":" ~ used.to!string ~ ":" ~ limit.to!string, "quota",
                NotificationPriority.medium, text("notification.quota", "@quota." ~ what),
                text("notification.quotaText", "@plan." ~ cast(string) entry.plan, used.to!string, limit.to!string),
                now, "tenant", t.value);
          }

          quota("instances", q.instances, instances.length);
          quota("bindings", q.bindings, repos.bindings.findAll(t).count!(b => !b.status.isEnded));
          quota("users", q.users, repos.users.countAll(t));
        }
      } else
        foreach (entry; repos.tenants.findAll(provider))
          if (!entry.isActive)
            items ~= Notification("suspendedTenant:" ~ entry.id.value ~ ":" ~ entry.updatedAt.toStdTime.to!string,
              "suspendedTenant", NotificationPriority.low, text("notification.suspendedTenant", entry.id.value),
              text("notification.suspendedTenantText"), entry.updatedAt.toStdTime, "tenant", entry.id.value);
      foreach (u; repos.users.findAll(t))
        if (u.isLockedAt(now))
          items ~= Notification("lockedUser:" ~ u.id.value ~ ":" ~ (u.locked ? "admin" : u.lockedUntil.to!string),
            "lockedUser", NotificationPriority.high, text("notification.lockedUser", u.id.value),
            text("notification.lockedUserText"), u.updatedAt.toStdTime, "user", u.id.value);
      auto failures = repos.logs.findSince(t, plusDays(now, -1)).filter!(e => e.eventType == "login.failed").array;
      if (failures.length >= 3)
        items ~= Notification("failedLogins:" ~ isoDateText(now) ~ ":" ~ failures.length.to!string, "failedLogins",
          NotificationPriority.medium, text("notification.failedLogins", failures.length.to!string),
          text("notification.failedLoginsText"), failures[0].createdAt.toStdTime, "log", "");
    }
    // most urgent first, then the newest
    static int rank(NotificationPriority p) {
      return p == NotificationPriority.high ? 0 : p == NotificationPriority.medium ? 1 : 2;
    }

    items.sort!((a, b) => rank(a.priority) != rank(b.priority) ? rank(a.priority) < rank(b.priority)
        : a.createdAt != b.createdAt ? a.createdAt > b.createdAt : a.id < b.id);
    return items;
  }
}
