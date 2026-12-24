/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Computes the notifications of the header (INotifications):
///
///   connectorError   a zero-copy connector in error (high)
///   shareError       a data product share in error (high)
///   requestFailed    a failed provisioning request (its requester and Manage; high)
///   requestsPending  requests waiting for the account management (Manage; medium)
///   sharesStale      active shares not synchronized for a day (medium)
///   warehousesAlwaysOn  warehouses that run without auto suspend (medium)
///   quota            80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant  a registered tenant is suspended (Admin of the provider; low)
///   change           configuration and operation changes of others (24 h)
///   lockedUser       a locked account (Admin; high)
///   failedLogins     three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same state, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.snowflake.application.services.notifications;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected SnowflakeRepositories repos;
  protected IClock clock;
  protected SnowflakePolicy policy;

  this(SnowflakeRepositories repos, IClock clock, SnowflakePolicy policy) {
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

    // ── connectors, shares, warehouses, requests ──────────────────────────
    string[string] accounts; /// id → name
    foreach (a; repos.accounts.findAll(t))
      accounts[a.id.value] = a.name;
    string accountName(string id) {
      return accounts.get(id, id);
    }

    foreach (c; repos.connectors.findAll(t))
      if (c.status == ConnectorStatus.error_)
        attention("connectorError", NotificationPriority.high, c.id.value, c.name, accountName(c.accountId.value),
          c.updatedAt.toStdTime, "connector");
    size_t stale;
    long lastStale;
    foreach (s; repos.shares.findAll(t)) {
      if (s.status == ShareStatus.error_)
        attention("shareError", NotificationPriority.high, s.id.value, s.shareName, accountName(s.accountId.value),
          s.updatedAt.toStdTime, "share");
      if (s.isStale(now)) {
        stale++;
        lastStale = max(lastStale, s.lastSyncAt);
      }
    }
    summary("sharesStale", stale, lastStale, "share");
    size_t alwaysOn;
    long lastAlwaysOn;
    foreach (w; repos.warehouses.findAll(t))
      if (w.status.isRunning && w.autoSuspend == 0) {
        alwaysOn++;
        lastAlwaysOn = max(lastAlwaysOn, w.updatedAt.toStdTime);
      }
    summary("warehousesAlwaysOn", alwaysOn, lastAlwaysOn, "warehouse");
    size_t pending;
    long lastPending;
    foreach (q; repos.requests.findAll(t)) {
      if (q.status == ProvisioningStatus.failed && (caller.has(manageScope) || q.requestedBy == caller.user.value))
        attention("requestFailed", NotificationPriority.high, q.id.value, q.accountName, q.errorMessage, q.completedAt,
          "request");
      if (q.status == ProvisioningStatus.pending) {
        pending++;
        lastPending = max(lastPending, q.createdAt.toStdTime);
      }
    }
    if (caller.has(manageScope))
      summary("requestsPending", pending, lastPending, "request");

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
      auto name = e.subject, accountId = "";
      if (details.isObject) {
        if (textField(details, "name").length)
          name = textField(details, "name");
        accountId = textField(details, "accountId");
      }
      if (accountId in accounts)
        name ~= " (" ~ accounts[accountId] ~ ")";
      // where to look: the resource itself, else its account
      string targetType, targetId;
      if (!e.eventType.endsWith(".deleted")) {
        targetType = e.eventType[0 .. max(0, e.eventType.indexOf('.'))];
        targetId = e.subject;
      } else if (accountId in accounts) {
        targetType = "account";
        targetId = accountId;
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

          quota("accounts", q.accounts, accounts.length);
          quota("warehouses", q.warehouses, repos.warehouses.countAll(t));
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
