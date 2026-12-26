/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Computes the notifications of the header (INotifications):
///
///   brokerFailed     the catalog of a broker cannot be fetched (high)
///   instanceFailed   a service instance is failed or orphaned (high)
///   operationsFailed operations failed in the last 24 h (medium)
///   quota            80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant  a registered tenant is suspended (Admin of the provider; low)
///   change           configuration and operation changes of others (24 h)
///   lockedUser       a locked account (Admin; high)
///   failedLogins     three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.service_manager.application.services.notifications;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

/// The name in the details of an entry, else its subject.
private string nameOf(const LogEntry e) {
  try {
    auto name = textField(parseJsonString(e.details), "name");
    return name.length ? name : e.subject;
  } catch (Exception)
    return e.subject;
}

class NotificationService : INotifications {
  protected ServiceManagerRepositories repos;
  protected IClock clock;
  protected ServiceManagerPolicy policy;

  this(ServiceManagerRepositories repos, IClock clock, ServiceManagerPolicy policy) {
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

    // ── services ──────────────────────────────────────────────────────────
    foreach (b; repos.brokers.findAll(t))
      if (b.status == ServiceBrokerStatus.registrationFailed || b.catalogError.length)
        items ~= Notification("brokerFailed:" ~ b.id.value ~ ":" ~ b.lastCatalogFetch.to!string, "brokerFailed",
          NotificationPriority.high, text("notification.brokerFailed", b.name), b.catalogError, b.updatedAt, "broker", b.id.value);

    size_t instanceCount;
    foreach (i; repos.instances.findAll(t)) {
      instanceCount++;
      if (i.status == ServiceInstanceStatus.failed || i.status == ServiceInstanceStatus.orphaned)
        items ~= Notification("instanceFailed:" ~ i.id.value ~ ":" ~ i.updatedAt.to!string, "instanceFailed",
          NotificationPriority.high, text("notification.instanceFailed", i.name, "@instanceStatus." ~ cast(string) i.status),
          text("notification.instanceFailedText"), i.updatedAt, "instance", i.id.value);
    }

    auto failed = repos.operations.findByStatus(t, OperationStatus.failed)
      .filter!(o => o.completedAt >= plusDays(now, -1)).array;
    if (failed.length) {
      auto last = failed.map!(o => o.completedAt).maxElement;
      items ~= Notification("operationsFailed:" ~ failed.length.to!string ~ ":" ~ last.to!string, "operationsFailed",
        NotificationPriority.medium, text("notification.operationsFailed", failed.length.to!string),
        text("notification.operationsFailedText"), last, "operation", "");
    }

    // ── recent changes of others ──────────────────────────────────────────
    size_t changes;
    foreach (e; repos.logs.findSince(t, plusDays(now, -1))) {
      if (changes >= maxChangeNotifications)
        break;
      if ((e.category != LogCategory.configuration && e.category != LogCategory.operation) || e.createdBy == caller.user)
        continue;
      auto key = "change." ~ e.eventType;
      if (catalogText(language, key) == key)
        continue; // not a reported change
      auto kind = e.eventType[0 .. max(0, e.eventType.indexOf('.'))];
      auto gone = e.eventType.endsWith(".deleted");
      items ~= Notification("change:" ~ e.id.value, "change", NotificationPriority.low,
        text("notification.change", catalogText(language, key), nameOf(e)), text("notification.changeText", e.createdBy.value),
        e.createdAt, gone ? "" : kind, gone ? "" : e.subject);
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

          quota("instances", q.instances, instanceCount);
          quota("bindings", q.bindings, repos.bindings.countAll(t));
          quota("users", q.users, repos.users.countAll(t));
        }
      } else
        foreach (entry; repos.tenants.findAll(provider))
          if (!entry.isActive)
            items ~= Notification("suspendedTenant:" ~ entry.id.value ~ ":" ~ entry.updatedAt.to!string,
              "suspendedTenant", NotificationPriority.low, text("notification.suspendedTenant", entry.id.value),
              text("notification.suspendedTenantText"), entry.updatedAt, "tenant", entry.id.value);
      foreach (u; repos.users.findAll(t))
        if (u.isLockedAt(now))
          items ~= Notification("lockedUser:" ~ u.id.value ~ ":" ~ (u.locked ? "admin" : u.lockedUntil.to!string),
            "lockedUser", NotificationPriority.high, text("notification.lockedUser", u.id.value),
            text("notification.lockedUserText"), u.updatedAt, "user", u.id.value);
      auto failures = repos.logs.findSince(t, plusDays(now, -1)).filter!(e => e.eventType == "login.failed").array;
      if (failures.length >= 3)
        items ~= Notification("failedLogins:" ~ isoDateText(now) ~ ":" ~ failures.length.to!string, "failedLogins",
          NotificationPriority.medium, text("notification.failedLogins", failures.length.to!string),
          text("notification.failedLoginsText"), failures[0].createdAt, "log", "");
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
