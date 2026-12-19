/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The notifications of the header (INotifications), computed from the
/// current state on request:
///
///   failedMessages     failed messages of a flow that were neither retried
///                      nor cancelled (Operate; high)
///   failedDeployment   a flow whose deployment failed (Operate; high)
///   undeployedChanges  a started flow whose design time is ahead of the
///                      runtime (Develop; low)
///   fullQueue          a queue at its capacity (Operate; medium)
///   failingWebhook   three failed deliveries in a row (Configure; medium)
///   expiringAccount  a service account expires within
///                    accountExpiryWarningDays (Configure; medium)
///   quota            80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant  a registered tenant is suspended (Admin of the provider; low)
///   change           changes of others (24 h)
///   lockedUser       a locked account (Admin)
///   failedLogins     three or more failed logins in 24 h (Admin)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language.
module uim.platform.integration_suite.application.services.notifications;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;
/// Most flow notifications (the newest).
enum size_t maxFlowNotifications = 20;

/// The target type of an event prefix ("api" → "apiProxy", "topic" → "subscription").
string targetTypeOf(string eventPrefix) pure {
  switch (eventPrefix) {
  case "api":
    return "apiProxy";
  case "product":
    return "apiProduct";
  case "topic":
    return "subscription";
  default:
    return eventPrefix;
  }
}

class NotificationService : INotifications {
  protected IsuRepositories repos;
  protected IClock clock;
  protected IsuPolicy policy;

  this(IsuRepositories repos, IClock clock, IsuPolicy policy) {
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

    auto since = plusDays(now, -1);

    // ── message monitor ───────────────────────────────────────────────────
    if (caller.has(operateScope)) {
      long[string] failed;
      long[string] lastFailure;
      foreach (m; repos.messages.findAll(t))
        if (needsAttention(m.status)) {
          failed[m.flowId]++;
          lastFailure[m.flowId] = max(lastFailure.get(m.flowId, 0), m.processedAt);
        }
      size_t flows;
      foreach (flowId, count; failed) {
        if (flows++ >= maxFlowNotifications)
          break;
        items ~= Notification("failedMessages:" ~ flowId ~ ":" ~ count.to!string ~ ":" ~ lastFailure[flowId].to!string,
          "failedMessages", NotificationPriority.high, text("notification.failedMessages", flowId),
          text("notification.failedMessagesText", count.to!string), lastFailure[flowId], "flow", flowId);
      }
    }

    // ── deployments ───────────────────────────────────────────────────────
    foreach (f; repos.flows.findAll(t)) {
      if (f.runtimeStatus == RuntimeStatus.error_ && caller.has(operateScope))
        items ~= Notification("failedDeployment:" ~ f.id.value ~ ":" ~ f.deployedAt.to!string, "failedDeployment",
          NotificationPriority.high, text("notification.failedDeployment", f.name),
          text("notification.failedDeploymentText", f.deploymentError), f.deployedAt, "flow", f.id.value, f.packageId);
      else if (f.hasUndeployedChanges && caller.has(developScope))
        items ~= Notification("undeployedChanges:" ~ f.id.value ~ ":" ~ f.version_, "undeployedChanges",
          NotificationPriority.low, text("notification.undeployedChanges", f.name),
          text("notification.undeployedChangesText", f.deployedVersion, f.version_), f.updatedAt.toStdTime, "flow",
          f.id.value, f.packageId);
    }

    // ── queues ────────────────────────────────────────────────────────────
    if (caller.has(operateScope))
      foreach (q; repos.queues.findAll(t))
        if (q.isFull)
          items ~= Notification("fullQueue:" ~ q.id.value ~ ":" ~ q.lastEnqueuedAt.to!string, "fullQueue",
            NotificationPriority.medium, text("notification.fullQueue", q.name),
            text("notification.fullQueueText", q.messageCount.to!string, q.maxMessages.to!string), q.lastEnqueuedAt,
            "queue", q.id.value);

    // ── webhooks ──────────────────────────────────────────────────────────
    if (caller.has(configureScope))
      foreach (w; repos.webhooks.findAll(t))
        if (w.active && w.isFailing)
          items ~= Notification("failingWebhook:" ~ w.id.value ~ ":" ~ w.failures.to!string, "failingWebhook",
            NotificationPriority.medium, text("notification.failingWebhook", w.name),
            text("notification.failingWebhookText", w.consecutiveFailures.to!string, w.lastStatus.to!string,
              w.lastError.length ? w.lastError : "-"), w.lastDeliveryAt, "webhook", w.id.value);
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
    size_t changes;
    foreach (e; repos.logs.findSince(t, since)) {
      if (changes >= maxChangeNotifications)
        break;
      if ((e.category != LogCategory.configuration && e.category != LogCategory.operation) || e.createdBy == caller.user)
        continue;
      auto key = "change." ~ e.eventType;
      if (catalogText(language, key) == key)
        continue; // not a reported change
      auto kind = targetTypeOf(e.eventType[0 .. e.eventType.indexOf('.')]);
      auto deleted = e.eventType.endsWith(".deleted");
      items ~= Notification("change:" ~ e.id.value, "change", NotificationPriority.low,
        text("notification.change", catalogText(language, key), e.subject),
        text("notification.changeText", isoTimeText(e.createdAt.toStdTime), e.createdBy.value),
        e.createdAt.toStdTime, deleted ? "" : kind, e.subject);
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

          quota("flows", q.flows, repos.flows.countAll(t));
          quota("messages", q.messagesPerDay, repos.messages.countSince(t, since));
          quota("apiProxies", q.apiProxies, repos.apiProxies.countAll(t));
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

