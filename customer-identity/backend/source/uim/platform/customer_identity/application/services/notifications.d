/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The notifications of the header (INotifications), computed from the
/// current state on request:
///
///   failedExecution    an execution of the last 24 hours failed or timed
///                      out (high when it was started by the caller, a
///                      schedule or a trigger; else medium)
///   approval           an execution waits for the caller's approval
///                      (Execute, not the starter, an allowed approver; high)
///   waiting            an own execution waits for someone else (low)
///   failedSchedule     the last run of a schedule failed (medium)
///   expiringAccount    a service account expires within
///                      accountExpiryWarningDays (Configure; medium)
///   quota              80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant    a registered tenant is suspended (Admin of the provider; low)
///   change             changes of others (24 h)
///   lockedUser         a locked account (Admin)
///   failedLogins       three or more failed logins in 24 h (Admin)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language.
module uim.platform.customer_identity.application.services.notifications;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected CidRepositories repos;
  protected IClock clock;
  protected CidPolicy policy;

  this(CidRepositories repos, IClock clock, CidPolicy policy) {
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

    string[string] commandNames;
    foreach (c; repos.commands.findAll(t))
      commandNames[c.id.value] = c.name;
    string commandName(string id) {
      return commandNames.get(id, id);
    }

    // ── executions ────────────────────────────────────────────────────────
    auto since = plusDays(now, -1);
    auto executions = repos.executions.findAll(t);
    foreach (e; executions) {
      auto name = commandName(e.commandId.value);
      if ((e.status == ExecutionStatus.failed || e.status == ExecutionStatus.timedOut) && e.finishedAt >= since) {
        auto mine = e.createdBy == caller.user || e.trigger == ExecutionTrigger.schedule
          || e.trigger == ExecutionTrigger.event;
        items ~= Notification("failedExecution:" ~ e.id.value, "failedExecution", mine
            ? NotificationPriority.high : NotificationPriority.medium, text("notification.failedExecution", name,
              "@status." ~ cast(string) e.status), text("notification.failedExecutionText", e.message.length
              ? e.message : "-", e.createdBy.value), e.finishedAt, "execution", e.id.value, e.commandId.value);
      } else if (e.isWaiting) {
        if (e.createdBy == caller.user)
          items ~= Notification("waiting:" ~ e.id.value, "waiting", NotificationPriority.low,
            text("notification.waiting", name), text("notification.waitingText", e.waitingStep, e.message),
            e.updatedAt.toStdTime, "execution", e.id.value, e.commandId.value);
        else if (caller.has(executeScope) && mayApprove(e, caller.user.value))
          items ~= Notification("approval:" ~ e.id.value, "approval", NotificationPriority.high,
            text("notification.approval", name), text("notification.approvalText", e.createdBy.value, e.message),
            e.updatedAt.toStdTime, "execution", e.id.value, e.commandId.value);
      }
    }
    // ── schedules ─────────────────────────────────────────────────────────
    foreach (x; repos.schedules.findAll(t))
      if (x.lastStatus == "failed" || x.lastStatus == "timedOut")
        items ~= Notification("failedSchedule:" ~ x.id.value ~ ":" ~ x.lastRunAt.to!string, "failedSchedule",
          NotificationPriority.medium, text("notification.failedSchedule", x.name),
          text("notification.failedScheduleText", isoTimeText(x.lastRunAt), x.nextRunAt > 0 ? isoTimeText(x.nextRunAt)
            : "-"), x.lastRunAt, "schedule", x.id.value, x.commandId);
    // ── service accounts ──────────────────────────────────────────────────
    if (caller.has(configureScope) && policy.accountExpiryWarningDays > 0)
      foreach (a; repos.accounts.findAll(t))
        if (a.status == AccountStatus.active && a.expiresAt > 0 && a.expiresAt <= plusDays(now,
            policy.accountExpiryWarningDays))
          items ~= Notification("expiringAccount:" ~ a.id.value ~ ":" ~ a.expiresAt.to!string, "expiringAccount",
            NotificationPriority.medium, text(a.expiresAt <= now ? "notification.expiredAccount"
              : "notification.expiringAccount", a.name), text("notification.expiringAccountText", isoDateText(a.expiresAt)),
            min(now, a.expiresAt), "account", a.id.value);
    // ── recent changes of others ──────────────────────────────────────────
    string parent;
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
      string name = e.subject, targetType = deleted ? "" : kind, targetId = e.subject;
      if (kind == "command")
        name = commandName(e.subject);
      else if (kind == "inputset")
        targetType = deleted ? "" : "inputSet";
      else if (kind == "execution") {
        foreach (x; executions)
          if (x.id.value == e.subject) {
            name = commandName(x.commandId.value) ~ " · " ~ isoTimeText(x.startedAt);
            parent = x.commandId.value;
          }
      }
      items ~= Notification("change:" ~ e.id.value, "change", NotificationPriority.low,
        text("notification.change", catalogText(language, key), name),
        text("notification.changeText", isoTimeText(e.createdAt.toStdTime), e.createdBy.value),
        e.createdAt.toStdTime, targetType, targetId, parent);
      parent = "";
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

          quota("commands", q.commands, repos.commands.findAll(t).count!(c => !c.builtIn));
          quota("executions", q.executionsPerDay, repos.executions.countSince(t, since));
          quota("schedules", q.schedules, repos.schedules.countAll(t));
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
    items.sort!((a, b) => a.createdAt != b.createdAt ? a.createdAt > b.createdAt : a.id < b.id);
    return items;
  }
}

/// May the user decide the waiting step (not the starter; one of the
/// approvers of the step, if it names any)?
bool mayApprove(const Execution e, string user) {
  if (!e.isWaiting || e.createdBy.value == user)
    return false;
  try {
    auto d = e.definition;
    auto i = cast(size_t) e.currentStep;
    if (i >= d.steps.length)
      return false;
    auto approvers = cleanList(d.steps[i].configValue("approvers").split(","));
    return approvers.length == 0 || approvers.canFind(user);
  } catch (CustomerIdentityException)
    return false;
}
