/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Computes the notifications of the header (INotifications):
///
///   operationFailed   an operation failed in the last 24 h, unless a later
///                     one repaired its solution (high)
///   operationRunning  an active operation of the caller (medium)
///   operationFinished an operation of the caller finished in the last 24 h (low)
///   updateAvailable   a newer archive of a deployed solution (Deploy; medium)
///   quota             80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant   a registered tenant is suspended (Admin of the provider; low)
///   change            configuration and operation changes of others (24 h)
///   lockedUser        a locked account (Admin; high)
///   failedLogins      three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same fact, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.solution_lifecycle.application.services.notifications;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected SolutionLifecycleRepositories repos;
  protected IClock clock;
  protected SolutionLifecyclePolicy policy;

  this(SolutionLifecycleRepositories repos, IClock clock, SolutionLifecyclePolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  Notification[] list(TenantId t, const Caller caller, string language) {
    caller.require(readScope);
    auto now = clock.now;
    auto yesterday = plusDays(now, -1);
    Notification[] items;
    string text(string key, const string[] args...) {
      return renderMessage(language, key, args);
    }

    // ── operations ────────────────────────────────────────────────────────
    auto solutions = repos.solutions.findAll(t);
    auto subscriptions = repos.subscriptions.findAll(t);
    bool[string] unrepaired; /// operations that left their target failed
    foreach (m; solutions)
      if (m.status == MtaStatus.failed)
        unrepaired[m.lastOperationId.value] = true;
    foreach (s; subscriptions)
      if (s.status == SubscriptionStatus.failed)
        unrepaired[s.lastOperationId.value] = true;
    foreach (o; repos.operations.findAll(t)) {
      auto what = "@operationType." ~ cast(string) o.operationType;
      if (o.status == OperationStatus.failed && o.finishedAt >= yesterday && o.id.value in unrepaired)
        items ~= Notification("operationFailed:" ~ o.id.value, "operationFailed", NotificationPriority.high,
          text("notification.operationFailed", what, o.mtaId), o.errorMessage, o.finishedAt, "operation", o.id.value);
      else if (o.createdBy == caller.user && o.isActive)
        items ~= Notification("operationRunning:" ~ o.id.value, "operationRunning", NotificationPriority.medium,
          text("notification.operationRunning", what, o.mtaId), text("notification.operationRunningText",
            o.progressPercent.to!string, o.progressMessage), o.startedAt, "operation", o.id.value);
      else if (o.createdBy == caller.user && o.status == OperationStatus.finished && o.finishedAt >= yesterday)
        items ~= Notification("operationFinished:" ~ o.id.value, "operationFinished", NotificationPriority.low,
          text("notification.operationFinished", what, o.mtaId), text("notification.operationFinishedText", o.mtaVersion),
          o.finishedAt, "operation", o.id.value);
    }
    if (caller.has(deployScope)) {
      auto archives = repos.archives.findAll(t);
      foreach (m; solutions)
        if (m.isRunning && !m.isBusy) {
          auto a = updateFor(m, archives);
          if (!a.isNull)
            items ~= Notification("updateAvailable:" ~ m.id.value ~ ":" ~ a.id.value, "updateAvailable",
              NotificationPriority.medium, text("notification.updateAvailable", m.mtaId ~ (m.spaceId.length ? " (" ~ m.spaceId
                ~ ")" : "")), text("notification.updateAvailableText", m.mtaVersion, a.mtaVersion), a.createdAt.toStdTime,
              "solution", m.id.value);
        }
    }

    // ── recent changes of others ──────────────────────────────────────────
    size_t changes;
    foreach (e; repos.logs.findSince(t, yesterday)) {
      if (changes >= maxChangeNotifications)
        break;
      if ((e.category != LogCategory.configuration && e.category != LogCategory.operation) || e.createdBy == caller.user)
        continue;
      auto key = "change." ~ e.eventType;
      if (catalogText(language, key) == key)
        continue; // not a reported change
      auto name = memberText(jsonOrUndefined(e.details), "name");
      auto kind = e.eventType[0 .. max(0, e.eventType.indexOf('.'))];
      auto gone = [".deleted", ".undeployed", ".unsubscribed"].any!(end => e.eventType.endsWith(end));
      items ~= Notification("change:" ~ e.id.value, "change", NotificationPriority.low,
        text("notification.change", catalogText(language, key), name.length ? name : e.subject),
        text("notification.changeText", e.createdBy.value),
        e.createdAt.toStdTime, gone ? "" : kind, gone ? "" : e.subject);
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

          quota("solutions", q.solutions, solutions.length);
          quota("subscriptions", q.subscriptions, subscriptions.count!(s => s.isInUse));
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
      auto failures = repos.logs.findSince(t, yesterday).filter!(e => e.eventType == "login.failed").array;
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
