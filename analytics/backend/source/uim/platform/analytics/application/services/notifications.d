/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The notifications of the header (INotifications), computed from the
/// current state on request:
///
///   connectionError  a connection whose last check failed (high)
///   unusableAsset    a published asset on a connection that is not active (medium)
///   staleDraft       own drafts not changed for staleDraftDays (low)
///   quota            80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant  a registered tenant is suspended (Admin of the provider; low)
///   change           changes of others (24 h)
///   lockedUser       a locked account (Admin; high)
///   failedLogins     three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.analytics.application.services.notifications;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected AnalyticsRepositories repos;
  protected IClock clock;
  protected AnalyticsPolicy policy;

  this(AnalyticsRepositories repos, IClock clock, AnalyticsPolicy policy) {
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

    // ── content ───────────────────────────────────────────────────────────
    string[string] names;
    auto since = plusDays(now, -1);
    auto connections = repos.connections.findAll(t);
    bool[string] usable;
    foreach (c; connections) {
      names[c.id.value] = c.name;
      usable[c.id.value] = c.usable;
      if (c.status == ConnectionStatus.error)
        items ~= Notification("connectionError:" ~ c.id.value ~ ":" ~ c.lastCheckedAt.to!string, "connectionError",
          NotificationPriority.high, text("notification.connectionError", c.name),
          c.lastError.length ? decodeMessage(language, c.lastError) : text("notification.connectionErrorText"),
          c.lastCheckedAt > 0 ? c.lastCheckedAt : c.updatedAt.toStdTime, "connection", c.id.value);
    }
    auto assets = repos.assets.findAll(t);
    auto stale = plusDays(now, -policy.staleDraftDays);
    size_t staleDrafts;
    long lastStale;
    foreach (a; assets) {
      names[a.id.value] = a.name;
      if (a.isPublished && !a.connectionId.isNull && !usable.get(a.connectionId.value, false))
        items ~= Notification("unusableAsset:" ~ a.id.value ~ ":" ~ a.connectionId.value, "unusableAsset",
          NotificationPriority.medium, text("notification.unusableAsset", a.name),
          text("notification.unusableAssetText", names.get(a.connectionId.value, a.connectionId.value)), now, "asset",
          a.id.value);
      if (a.status == AssetStatus.draft && a.createdBy == caller.user && a.updatedAt.toStdTime < stale) {
        staleDrafts++;
        lastStale = max(lastStale, a.updatedAt.toStdTime);
      }
    }
    if (staleDrafts)
      items ~= Notification("staleDrafts:" ~ isoDateText(now) ~ ":" ~ staleDrafts.to!string, "staleDrafts",
        NotificationPriority.low, text("notification.staleDrafts", staleDrafts.to!string),
        text("notification.staleDraftsText", policy.staleDraftDays.to!string), lastStale, "asset", "");

    // ── recent changes of others ──────────────────────────────────────────
    size_t changes;
    foreach (e; repos.logs.findSince(t, since)) {
      if (changes >= maxChangeNotifications)
        break;
      if ((e.category != LogCategory.configuration && e.category != LogCategory.content) || e.createdBy == caller.user)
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

          quota("connections", q.connections, connections.length);
          quota("assets", q.assets, assets.length);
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
