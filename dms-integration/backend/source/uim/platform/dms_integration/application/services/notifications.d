/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The notifications of the header (INotifications), computed from the
/// current state on request:
///
///   repositoryError   a connected repository whose last check failed (high)
///   capacity          a repository uses 80 % of its capacity (medium)
///   expired           active documents past their validity (high)
///   expiring          a visible active document expires within expiryWarningDays (medium)
///   checkedOut        own check-outs older than staleCheckoutDays (low)
///   checkedOutOthers  check-outs of others older than staleCheckoutDays (Manage; medium)
///   quota             80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant   a registered tenant is suspended (Admin of the provider; low)
///   change            changes of others (24 h)
///   lockedUser        a locked account (Admin; high)
///   failedLogins      three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.dms_integration.application.services.notifications;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected DmsRepositories repos;
  protected IClock clock;
  protected DmsPolicy policy;

  this(DmsRepositories repos, IClock clock, DmsPolicy policy) {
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
    auto repositories = repos.repositories.findAll(t);
    foreach (r; repositories) {
      names[r.id.value] = r.name;
      if (r.lastError.length)
        items ~= Notification("repositoryError:" ~ r.id.value ~ ":" ~ r.lastCheckedAt.to!string, "repositoryError",
          NotificationPriority.high, text("notification.repositoryError", r.name), decodeMessage(language, r.lastError),
          r.lastCheckedAt > 0 ? r.lastCheckedAt : r.updatedAt.toStdTime, "repository", r.id.value);
      if (r.capacityLimitBytes > 0) {
        auto used = repositoryUsage(repos, t, r.id);
        if (TenantQuota.nearlyExhausted(r.capacityLimitBytes, used))
          items ~= Notification("capacity:" ~ r.id.value ~ ":" ~ (used * 10 / r.capacityLimitBytes).to!string,
            "capacity", NotificationPriority.medium, text("notification.capacity", r.name),
            text("notification.capacityText", (used * 100 / r.capacityLimitBytes).to!string, used.to!string,
              r.capacityLimitBytes.to!string), now, "repository", r.id.value);
      }
    }
    foreach (f; repos.folders.findAll(t))
      names[f.id.value] = f.name;
    auto documents = repos.documents.findAll(t);
    auto stale = plusDays(now, -policy.staleCheckoutDays);
    auto expiry = plusDays(now, policy.expiryWarningDays);
    auto manager = caller.has(manageScope);
    size_t ownCheckouts, expired;
    long lastCheckout, lastExpired;
    foreach (d; documents) {
      names[d.id.value] = d.name;
      if (!mayAccessDocument(repos, t, d, caller, PermissionLevel.read, now))
        continue;
      if (d.status == DocumentStatus.active && d.validTo.length) {
        if (d.isExpiredAt(now)) {
          expired++;
          lastExpired = max(lastExpired, parseIsoTime(d.validTo));
        } else if (d.isExpiredAt(expiry))
          items ~= Notification("expiring:" ~ d.id.value ~ ":" ~ d.validTo, "expiring", NotificationPriority.medium,
            text("notification.expiring", d.name, d.validTo), text("notification.expiringText"),
            d.updatedAt.toStdTime, "document", d.id.value);
      }
      if (d.isCheckedOut && d.checkedOutAt < stale) {
        if (d.checkedOutBy == caller.user) {
          ownCheckouts++;
          lastCheckout = max(lastCheckout, d.checkedOutAt);
        } else if (manager)
          items ~= Notification("checkedOutOthers:" ~ d.id.value ~ ":" ~ d.checkedOutAt.to!string, "checkedOutOthers",
            NotificationPriority.medium, text("notification.checkedOutOthers", d.name, d.checkedOutBy.value,
              isoDateText(d.checkedOutAt)), text("notification.checkedOutOthersText"), d.checkedOutAt, "document",
            d.id.value);
      }
    }
    if (expired)
      items ~= Notification("expired:" ~ isoDateText(now) ~ ":" ~ expired.to!string, "expired", NotificationPriority.high,
        text("notification.expired", expired.to!string), text("notification.expiredText"), lastExpired, "document", "");
    if (ownCheckouts)
      items ~= Notification("checkedOut:" ~ isoDateText(now) ~ ":" ~ ownCheckouts.to!string, "checkedOut",
        NotificationPriority.low, text("notification.checkedOut", ownCheckouts.to!string),
        text("notification.checkedOutText", policy.staleCheckoutDays.to!string), lastCheckout, "document", "");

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

          quota("repositories", q.repositories, repositories.length);
          quota("documents", q.documents, documents.length);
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
