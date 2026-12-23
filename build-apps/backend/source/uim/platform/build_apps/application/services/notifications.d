/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Computes the notifications of the header (INotifications):
///
///   buildFailed      an application whose last build failed (high)
///   notBuilt         applications changed since their last build (low)
///   quota            80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant  a registered tenant is suspended (Admin of the provider; low)
///   change           changes, builds and releases of others (24 h)
///   lockedUser       a locked account (Admin; high)
///   failedLogins     three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.build_apps.application.services.notifications;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected BuildAppsRepositories repos;
  protected IClock clock;
  protected BuildAppsPolicy policy;

  this(BuildAppsRepositories repos, IClock clock, BuildAppsPolicy policy) {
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

    // ── applications ──────────────────────────────────────────────────────
    auto applications = repos.applications.findAll(t);
    string[string] names;
    size_t notBuilt;
    long lastChange;
    foreach (a; applications) {
      names[a.id.value] = a.name;
      if (a.isArchived)
        continue;
      if (a.buildState == BuildState.failed)
        items ~= Notification("buildFailed:" ~ a.id.value ~ ":" ~ a.lastBuildId.value, "buildFailed",
          NotificationPriority.high, text("notification.buildFailed", a.name),
          text("notification.buildFailedText", a.errors.to!string), a.lastBuildAt, "build", a.lastBuildId.value);
      else if (a.buildState == BuildState.notBuilt && a.builds > 0) {
        notBuilt++;
        lastChange = max(lastChange, a.updatedAt.toStdTime);
      }
    }
    if (notBuilt)
      items ~= Notification("notBuilt:" ~ notBuilt.to!string ~ ":" ~ lastChange.to!string, "notBuilt",
        NotificationPriority.low, text("notification.notBuilt", notBuilt.to!string), text("notification.notBuiltText"),
        lastChange, "application", "");

    // ── recent changes of others ──────────────────────────────────────────
    size_t changes;
    foreach (e; repos.logs.findSince(t, plusDays(now, -1))) {
      if (changes >= maxChangeNotifications)
        break;
      if ((e.category != LogCategory.design && e.category != LogCategory.operation) || e.createdBy == caller.user)
        continue;
      auto key = "change." ~ e.eventType;
      if (catalogText(language, key) == key)
        continue; // not a reported change
      auto details = jsonOrUndefined(e.details);
      auto name = e.subject, applicationId = e.eventType.startsWith("application.") ? e.subject : "";
      if (details.isObject) {
        if (textField(details, "name").length)
          name = textField(details, "name");
        if (textField(details, "applicationId").length)
          applicationId = textField(details, "applicationId");
      }
      string targetType, targetId; // where to look: the build, the component or the application
      if (e.eventType.startsWith("build.") && !e.eventType.endsWith(".deleted")) {
        targetType = "build";
        targetId = e.subject;
      } else if (e.eventType.startsWith("component.") && !e.eventType.endsWith(".deleted")) {
        targetType = "component";
        targetId = e.subject;
      } else if (applicationId in names) {
        targetType = "application";
        targetId = applicationId;
      }
      if (applicationId in names && names[applicationId] != name && !e.eventType.startsWith("application."))
        name ~= " (" ~ names[applicationId] ~ ")";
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

          quota("applications", q.applications, applications.length);
          quota("buildsPerDay", q.buildsPerDay, repos.builds.countSince(t, plusDays(now, -1)));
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
