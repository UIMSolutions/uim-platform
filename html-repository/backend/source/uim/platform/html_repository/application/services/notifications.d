/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Computes the notifications of the header (INotifications):
///
///   deploymentFailed  a deployment failed in the last 24 hours (high)
///   routeBroken       an enabled route points to an application without
///                     an active version (high)
///   hostFull          an app host uses 80 % of its size limit (medium)
///   hostSuspended     a suspended app host (low)
///   quota             80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant   a registered tenant is suspended (Admin of the provider; low)
///   change            configuration and operation changes of others (24 h)
///   lockedUser        a locked account (Admin; high)
///   failedLogins      three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.html_repository.application.services.notifications;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected HtmlRepositoryRepositories repos;
  protected IClock clock;
  protected HtmlRepositoryPolicy policy;

  this(HtmlRepositoryRepositories repos, IClock clock, HtmlRepositoryPolicy policy) {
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

    // ── repository ────────────────────────────────────────────────────────
    string[string] hostNames, appNames;
    bool[string] deployed;
    foreach (a; repos.apps.findAll(t)) {
      appNames[a.id.value] = a.name;
      if (a.isDeployed)
        deployed[a.id.value] = true;
    }
    foreach (h; repos.hosts.findAll(t)) {
      hostNames[h.id.value] = h.name;
      if (!h.isActive)
        items ~= Notification("hostSuspended:" ~ h.id.value ~ ":" ~ h.updatedAt.toStdTime.to!string, "hostSuspended",
          NotificationPriority.low, text("notification.hostSuspended", h.name), text("notification.hostSuspendedText",
            repos.apps.countByReference(t, "appHostId", h.id.value).to!string), h.updatedAt.toStdTime, "host", h.id.value);
      else if (h.ownsApps) {
        auto used = repos.files.bytesByReference(t, "appHostId", h.id.value);
        auto percent = usagePercent(used, h);
        if (percent >= 80)
          items ~= Notification("hostFull:" ~ h.id.value ~ ":" ~ (percent / 5 * 5).to!string, "hostFull",
            NotificationPriority.medium, text("notification.hostFull", h.name, percent.to!string),
            text("notification.hostFullText", humanSize(used), humanSize(h.sizeLimitBytes)), now, "host", h.id.value);
      }
    }
    foreach (r; repos.routes.findAll(t))
      if (r.enabled && r.appId.value !in deployed)
        items ~= Notification("routeBroken:" ~ r.id.value ~ ":" ~ r.appId.value, "routeBroken", NotificationPriority.high,
          text("notification.routeBroken", r.name), text("notification.routeBrokenText", appNames.get(r.appId.value,
            r.appId.value), r.source), r.updatedAt.toStdTime, "route", r.id.value);
    foreach (d; repos.deployments.findAll(t))
      if (!d.succeeded && d.createdAt.toStdTime >= plusDays(now, -1))
        items ~= Notification("deploymentFailed:" ~ d.id.value, "deploymentFailed", NotificationPriority.high,
          text("notification.deploymentFailed", d.appName, d.versionCode), text("notification.deploymentFailedText",
            d.message), d.createdAt.toStdTime, "app", d.appId.value);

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
      auto name = e.subject, appId = e.eventType.startsWith("app.") ? e.subject : "";
      if (details.isObject) {
        if (textField(details, "name").length)
          name = textField(details, "name");
        if (textField(details, "appId").length)
          appId = textField(details, "appId");
      }
      // where to look: the host, route or version itself, else the application
      string targetType, targetId;
      auto kind = e.eventType[0 .. max(0, e.eventType.indexOf('.'))];
      if ((kind == "host" || kind == "route" || kind == "version") && !e.eventType.endsWith(".deleted")) {
        targetType = kind;
        targetId = e.subject;
      } else if (appId in appNames) {
        targetType = "app";
        targetId = appId;
      }
      if (appId in appNames && appNames[appId] != name && kind != "app")
        name ~= " (" ~ appNames[appId] ~ ")";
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

          quota("appHosts", q.appHosts, hostNames.length);
          quota("apps", q.apps, appNames.length);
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
