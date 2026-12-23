/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Computes the notifications of the header (INotifications):
///
///   runFailed        the last composition run failed (high)
///   profilesOutdated the configuration or the records changed since the
///                    last successful run (medium)
///   neverComposed    sources are configured but nothing was composed (low)
///   quota            80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant  a registered tenant is suspended (Admin of the provider; low)
///   change           configuration changes and runs of others (24 h)
///   lockedUser       a locked account (Admin; high)
///   failedLogins     three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.datasphere_composer.application.services.notifications;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected ComposerRepositories repos;
  protected IClock clock;
  protected ComposerPolicy policy;

  this(ComposerRepositories repos, IClock clock, ComposerPolicy policy) {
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

    // ── composition ───────────────────────────────────────────────────────
    auto runs = repos.runs.findAll(t);
    runs.sort!((a, b) => a.startedAt < b.startedAt);
    CompositionRun lastSuccessful;
    foreach (run; runs)
      if (run.succeeded)
        lastSuccessful = run;
    if (runs.length && !runs[$ - 1].succeeded) {
      auto run = runs[$ - 1];
      items ~= Notification("runFailed:" ~ run.id.value, "runFailed", NotificationPriority.high,
        text("notification.runFailed"), text("notification.runFailedText", run.errors.to!string), run.startedAt, "run",
        run.id.value);
    }
    long lastChange = repos.records.lastChange(t);
    void changed(E)(E[] items) {
      foreach (e; items)
        lastChange = max(lastChange, e.updatedAt.stdTime);
    }

    changed(repos.providers.findAll(t));
    changed(repos.products.findAll(t));
    changed(repos.rules.findAll(t));
    changed(repos.configs.findAll(t));
    changed(repos.mappings.findAll(t));
    // deletions leave no entity behind: the audit log tells about them
    auto changedSince = !lastSuccessful.isNull && (lastChange > lastSuccessful.startedAt
        || repos.logs.findSince(t, lastSuccessful.startedAt + 1).any!(e => e.category == LogCategory.configuration));
    if (changedSince)
      items ~= Notification("profilesOutdated:" ~ lastSuccessful.id.value ~ ":" ~ lastChange.to!string, "profilesOutdated",
        NotificationPriority.medium, text("notification.profilesOutdated"), text("notification.profilesOutdatedText"),
        lastChange, "run", "");
    else if (lastSuccessful.isNull && runs.length == 0 && repos.configs.countAll(t) > 0)
      items ~= Notification("neverComposed", "neverComposed", NotificationPriority.low, text("notification.neverComposed"),
        text("notification.neverComposedText"), lastChange, "run", "");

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
      auto name = e.subject;
      if (details.isObject && textField(details, "name").length)
        name = textField(details, "name");
      // where to look: the resource itself unless it was deleted
      string targetType, targetId;
      auto dot = e.eventType.indexOf('.');
      auto kind = dot > 0 ? e.eventType[0 .. dot] : e.eventType;
      if (!e.eventType.endsWith(".deleted")) {
        targetType = kind == "record" ? "product" : kind;
        targetId = e.subject;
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

          quota("dataProducts", q.dataProducts, repos.products.countAll(t));
          quota("runsPerDay", q.runsPerDay, repos.runs.countSince(t, plusDays(now, -1)));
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
