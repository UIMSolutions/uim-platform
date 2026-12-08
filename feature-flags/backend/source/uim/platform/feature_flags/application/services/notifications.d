/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The notifications of the header (INotifications), computed from the
/// current state on request:
///
///   flagExpired    a temporary flag is past its expiry (high in production)
///   flagExpiring   a temporary flag expires within expiryWarningDays
///   flagUnused     an enabled flag has not been evaluated for unusedFlagDays
///   change         instances, flags and rules changed by others (24 h)
///   lockedUser     a locked account (Admin)
///   failedLogins   three or more failed logins in 24 h (Admin)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language.
module uim.platform.feature_flags.application.services.notifications;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected FflRepositories repos;
  protected IClock clock;
  protected IEvaluationCounter counter;
  protected FflPolicy policy;

  this(FflRepositories repos, IClock clock, IEvaluationCounter counter, FflPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.counter = counter;
    this.policy = policy;
  }

  Notification[] list(TenantId t, const Caller caller, string language) {
    caller.require(readScope);
    auto now = clock.now;
    Notification[] items;
    string text(string key, const string[] args...) {
      return renderMessage(language, key, args);
    }

    Instance[string] instances;
    foreach (i; repos.instances.findAll(t))
      instances[i.id.value] = i;
    string instanceName(string id) {
      auto i = id in instances;
      return i is null ? id : i.name;
    }

    // ── flags ─────────────────────────────────────────────────────────────
    string[string] flagNames;
    foreach (f; repos.flags.findAll(t)) {
      flagNames[f.id.value] = f.name;
      auto where = instanceName(f.instanceId.value);
      auto production = f.instanceId.value in instances && isProduction(instances[f.instanceId.value].environment);
      if (f.isExpiredAt(now))
        items ~= Notification("flagExpired:" ~ f.id.value ~ ":" ~ isoDateText(f.expiresAt), "flagExpired",
          production ? NotificationPriority.high : NotificationPriority.medium, text("notification.flagExpired", f.name),
          text("notification.flagExpiredText", f.name, where, isoDateText(f.expiresAt)), f.expiresAt, "flag", f.id.value,
          f.instanceId.value);
      else if (f.isTemporary && !f.isArchived && f.expiresAt <= plusDays(now, policy.expiryWarningDays))
        items ~= Notification("flagExpiring:" ~ f.id.value ~ ":" ~ isoDateText(f.expiresAt), "flagExpiring",
          NotificationPriority.low, text("notification.flagExpiring", f.name),
          text("notification.flagExpiringText", f.name, where, isoDateText(f.expiresAt)),
          plusDays(f.expiresAt, -policy.expiryWarningDays), "flag", f.id.value, f.instanceId.value);
      if (f.isEnabled) {
        auto tally = counter.pending(t, f.id.value);
        auto last = max(f.lastEvaluatedAt, tally.lastAt, f.createdAt.toStdTime);
        if (last < plusDays(now, -policy.unusedFlagDays))
          items ~= Notification("flagUnused:" ~ f.id.value ~ ":" ~ isoDateText(last), "flagUnused",
            NotificationPriority.low, text("notification.flagUnused", f.name),
            text("notification.flagUnusedText", f.name, where, policy.unusedFlagDays.to!string),
            plusDays(last, policy.unusedFlagDays), "flag", f.id.value, f.instanceId.value);
      }
    }

    // ── recent changes of others ──────────────────────────────────────────
    string[string] ruleFlags;
    string[string] ruleNames;
    foreach (r; repos.rules.findAll(t)) {
      ruleFlags[r.id.value] = r.flagId.value;
      ruleNames[r.id.value] = r.name;
    }
    size_t changes;
    foreach (e; repos.logs.findSince(t, plusDays(now, -1))) {
      if (changes >= maxChangeNotifications)
        break;
      if ((e.category != LogCategory.configuration && e.category != LogCategory.operation) || e.createdBy == caller.user)
        continue;
      auto key = "change." ~ e.eventType;
      if (catalogText(language, key) == key)
        continue; // not a reported change
      auto kind = e.eventType[0 .. e.eventType.indexOf('.')];
      auto deleted = e.eventType.endsWith(".deleted");
      string name = e.subject, targetType = deleted ? "" : kind, parent;
      if (kind == "flag")
        name = flagNames.get(e.subject, e.subject);
      else if (kind == "rule") {
        name = ruleNames.get(e.subject, e.subject);
        parent = ruleFlags.get(e.subject, "");
      } else if (kind == "instance")
        name = instanceName(e.subject);
      items ~= Notification("change:" ~ e.id.value, "change", NotificationPriority.low,
        text("notification.change", catalogText(language, key), name),
        text("notification.changeText", isoTimeText(e.createdAt.toStdTime), e.createdBy.value),
        e.createdAt.toStdTime, targetType, e.subject, parent);
      changes++;
    }

    // ── administration ────────────────────────────────────────────────────
    if (caller.has(adminScope)) {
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
    items.sort!((a, b) => a.createdAt != b.createdAt ? a.createdAt > b.createdAt : a.id < b.id);
    return items;
  }
}
