/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Computes the notifications of the header (INotifications):
///
///   endpointBroken     a private endpoint is rejected, failed or disconnected (high)
///   endpointPending    private endpoints await acceptance (medium)
///   instanceSuspended  a suspended service instance (low)
///   quota            80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant  a registered tenant is suspended (Admin of the provider; low)
///   change           configuration and operation changes of others (24 h)
///   lockedUser       a locked account (Admin; high)
///   failedLogins     three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.private_link.application.services.notifications;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected PrivateLinkRepositories repos;
  protected IClock clock;
  protected PrivateLinkPolicy policy;

  this(PrivateLinkRepositories repos, IClock clock, PrivateLinkPolicy policy) {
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

    // ── connectivity ──────────────────────────────────────────────────────
    string[string] names;
    foreach (i; repos.instances.findAll(t)) {
      names[i.id.value] = i.name;
      if (i.suspended)
        items ~= Notification("instanceSuspended:" ~ i.id.value ~ ":" ~ i.updatedAt.toStdTime.to!string,
          "instanceSuspended", NotificationPriority.low, text("notification.instanceSuspended", i.name),
          text("notification.instanceSuspendedText", repos.bindings.findByReference(t, "serviceInstanceId", i.id.value)
            .count!(b => b.isActive).to!string), i.updatedAt.toStdTime, "instance", i.id.value);
    }
    size_t pending;
    long lastRequest;
    foreach (e; repos.endpoints.findAll(t)) {
      if (isBroken(e.status))
        items ~= Notification("endpointBroken:" ~ e.id.value ~ ":" ~ cast(string) e.status ~ ":" ~ e.statusChangedAt.to!string,
          "endpointBroken", NotificationPriority.high, text("notification.endpointBroken", e.name,
            "@endpointStatus." ~ cast(string) e.status), text("notification.endpointBrokenText",
            names.get(e.serviceInstanceId.value, e.serviceInstanceId.value), e.statusMessage), e.statusChangedAt,
          "endpoint", e.id.value);
      else if (e.status == EndpointStatus.pendingAcceptance) {
        pending++;
        lastRequest = max(lastRequest, e.statusChangedAt);
      }
    }
    if (pending)
      items ~= Notification("endpointPending:" ~ pending.to!string ~ ":" ~ lastRequest.to!string, "endpointPending",
        NotificationPriority.medium, text("notification.endpointPending", pending.to!string),
        text("notification.endpointPendingText"), lastRequest, "endpoint", "");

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
      auto details = jsonOrUndefined(e.details);
      auto name = e.subject, instanceId = e.eventType.startsWith("instance.") ? e.subject : "";
      if (details.isObject) {
        if (textField(details, "name").length)
          name = textField(details, "name");
        if (textField(details, "serviceInstanceId").length)
          instanceId = textField(details, "serviceInstanceId");
      }
      // where to look: the endpoint or binding itself, else its instance
      string targetType, targetId;
      auto kind = e.eventType[0 .. max(0, e.eventType.indexOf('.'))];
      if ((kind == "endpoint" || kind == "binding") && !e.eventType.endsWith(".deleted")) {
        targetType = kind;
        targetId = e.subject;
      } else if (instanceId in names) {
        targetType = "instance";
        targetId = instanceId;
      }
      if (instanceId in names && names[instanceId] != name && kind != "instance")
        name ~= " (" ~ names[instanceId] ~ ")";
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

          quota("instances", q.instances, names.length);
          quota("bindings", q.bindings, repos.bindings.countActive(t));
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
