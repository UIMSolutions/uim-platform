/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The notifications of the header (INotifications), computed from the
/// current state on request:
///
///   brokerDown       a broker that is stopped, degraded or failed (high; degraded: medium)
///   bridgeDown       a bridge that is degraded or failed (medium)
///   queueBacklog     80 % of the spool or depth of a queue used (medium)
///   deadLetters      dead messages of a queue in 24 h (medium)
///   undelivered      messages in 24 h that no subscription or queue took (low)
///   quota            80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant  a registered tenant is suspended (Admin of the provider; low)
///   change           changes of others (24 h)
///   lockedUser       a locked account (Admin; high)
///   failedLogins     three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.event_mesh.application.services.notifications;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected EventMeshRepositories repos;
  protected IClock clock;
  protected EventMeshPolicy policy;

  this(EventMeshRepositories repos, IClock clock, EventMeshPolicy policy) {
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

    // ── the mesh ──────────────────────────────────────────────────────────
    string[string] names;
    auto since = plusDays(now, -1);
    auto brokers = repos.brokers.findAll(t);
    long[string] maxDepth;
    foreach (b; brokers) {
      names[b.id.value] = b.name;
      maxDepth[b.id.value] = b.maxQueueDepth;
      if (![BrokerServiceStatus.stopped, BrokerServiceStatus.degraded, BrokerServiceStatus.failed].canFind(b.status))
        continue;
      items ~= Notification("brokerDown:" ~ b.id.value ~ ":" ~ b.updatedAt.toStdTime.to!string, "brokerDown",
        b.status == BrokerServiceStatus.degraded ? NotificationPriority.medium : NotificationPriority.high,
        text("notification.brokerDown", b.name, "@enum." ~ cast(string) b.status), text("notification.brokerDownText"),
        b.updatedAt.toStdTime, "broker", b.id.value);
    }
    foreach (b; repos.bridges.findAll(t)) {
      names[b.id.value] = b.name;
      if (b.status == BridgeStatus.degraded || b.status == BridgeStatus.failed)
        items ~= Notification("bridgeDown:" ~ b.id.value ~ ":" ~ b.updatedAt.toStdTime.to!string, "bridgeDown",
          NotificationPriority.medium, text("notification.bridgeDown", b.name, "@enum." ~ cast(string) b.status),
          text("notification.bridgeDownText"), b.updatedAt.toStdTime, "bridge", b.id.value);
    }
    long[string] dead;
    long lastDead;
    bool[string] undelivered;
    long lastUndelivered;
    foreach (m; repos.messages.findAll(t)) {
      auto at = m.updatedAt.toStdTime;
      if (at < since)
        continue;
      if (m.status == MessageStatus.deadLettered) {
        dead[m.queueId.value]++;
        lastDead = max(lastDead, at);
      } else if (m.status == MessageStatus.rejected) {
        undelivered[m.publicationId] = true;
        lastUndelivered = max(lastUndelivered, at);
      }
    }
    auto loads = repos.messages.loads(t);
    auto queues = repos.queues.findAll(t);
    foreach (q; queues) {
      names[q.id.value] = q.name;
      if (auto load = q.id.value in loads) {
        auto spool = q.spoolBytes > 0 ? load.bytes * 100 / q.spoolBytes : 0;
        if (spool >= 80 || TenantQuota.nearlyExhausted(maxDepth.get(q.brokerServiceId.value, 0), load.depth))
          items ~= Notification("queueBacklog:" ~ q.id.value ~ ":" ~ load.depth.to!string, "queueBacklog",
            NotificationPriority.medium, text("notification.queueBacklog", q.name),
            text("notification.queueBacklogText", load.depth.to!string, spool.to!string), now, "queue", q.id.value);
      }
      if (auto n = q.id.value in dead)
        items ~= Notification("deadLetters:" ~ q.id.value ~ ":" ~ (*n).to!string, "deadLetters", NotificationPriority.medium,
          text("notification.deadLetters", (*n).to!string, q.name), text("notification.deadLettersText"), lastDead,
          "queue", q.id.value);
    }
    if (undelivered.length)
      items ~= Notification("undelivered:" ~ isoDateText(now) ~ ":" ~ undelivered.length.to!string, "undelivered",
        NotificationPriority.low, text("notification.undelivered", undelivered.length.to!string),
        text("notification.undeliveredText"), lastUndelivered, "message", "");
    foreach (e; repos.topics.findAll(t))
      names[e.id.value] = e.name;
    foreach (e; repos.subscriptions.findAll(t))
      names[e.id.value] = e.name;
    foreach (e; repos.schemas.findAll(t))
      names[e.id.value] = e.name;
    foreach (e; repos.applications.findAll(t))
      names[e.id.value] = e.name;

    // ── recent changes of others ──────────────────────────────────────────
    size_t changes;
    foreach (e; repos.logs.findSince(t, since)) {
      if (changes >= maxChangeNotifications)
        break;
      if (e.category != LogCategory.configuration || e.createdBy == caller.user)
        continue;
      auto key = "change." ~ e.eventType;
      if (catalogText(language, key) == key)
        continue; // not a reported change
      auto deleted = e.eventType.endsWith(".deleted");
      auto name = names.get(e.subject, e.subject);
      if (deleted && e.details.length) {
        try {
          auto d = parseJsonString(e.details);
          if ("name" in d && d["name"].type == Json.Type.string)
            name = d["name"].get!string;
        } catch (Exception) {
        }
      }
      items ~= Notification("change:" ~ e.id.value, "change", NotificationPriority.low,
        text("notification.change", catalogText(language, key), name),
        text("notification.changeText", e.createdBy.value),
        e.createdAt.toStdTime, deleted ? "" : e.eventType[0 .. e.eventType.indexOf('.')], deleted ? "" : e.subject);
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

          quota("brokers", q.brokers, brokers.length);
          quota("queues", q.queues, queues.length);
          quota("messagesPerDay", q.messagesPerDay, repos.messages.publicationsSince(t, since));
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
      auto failures = repos.logs.findSince(t, since).filter!(e => e.eventType == "login.failed").array;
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
