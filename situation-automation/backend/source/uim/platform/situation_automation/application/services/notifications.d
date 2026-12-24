/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Computes the notifications of the header (INotifications):
///
///   situationEscalated  an escalated situation (high)
///   situationOverdue    a situation past its target time, not yet escalated (high)
///   situationCritical   critical situations nobody is assigned to (medium)
///   situationAssigned   open situations assigned to the caller (medium)
///   quota            80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant  a registered tenant is suspended (Admin of the provider; low)
///   change           configuration and operation changes of others (24 h)
///   lockedUser       a locked account (Admin; high)
///   failedLogins     three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.situation_automation.application.services.notifications;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected SituationAutomationRepositories repos;
  protected IClock clock;
  protected SituationAutomationPolicy policy;

  this(SituationAutomationRepositories repos, IClock clock, SituationAutomationPolicy policy) {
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

    // ── situations ────────────────────────────────────────────────────────
    string[string] names; /// template id → name
    foreach (tpl; repos.templates.findAll(t))
      names[tpl.id.value] = tpl.name;
    size_t critical, mine;
    long lastCritical, lastMine;
    foreach (x; repos.situations.findAll(t)) {
      if (x.isClosed)
        continue;
      auto tplName = names.get(x.situationTemplateId.value, x.situationTemplateId.value);
      if (x.status == SituationStatus.escalated)
        items ~= Notification("situationEscalated:" ~ x.id.value ~ ":" ~ x.statusChangedAt.to!string,
          "situationEscalated", NotificationPriority.high, text("notification.situationEscalated", x.name),
          text("notification.situationEscalatedText", tplName, x.statusMessage).stripRight, x.statusChangedAt,
          "situation", x.id.value);
      else if (x.isOverdue(now))
        items ~= Notification("situationOverdue:" ~ x.id.value ~ ":" ~ x.dueAt.to!string, "situationOverdue",
          NotificationPriority.high, text("notification.situationOverdue", x.name),
          text("notification.situationOverdueText", tplName), x.dueAt, "situation", x.id.value);
      if (x.severity == SituationSeverity.critical && x.assignedTo.length == 0) {
        critical++;
        lastCritical = max(lastCritical, x.detectedAt);
      }
      if (x.assignedTo.length && x.assignedTo == caller.user.value) {
        mine++;
        lastMine = max(lastMine, x.updatedAt.toStdTime);
      }
    }
    if (critical)
      items ~= Notification("situationCritical:" ~ critical.to!string ~ ":" ~ lastCritical.to!string, "situationCritical",
        NotificationPriority.medium, text("notification.situationCritical", critical.to!string),
        text("notification.situationCriticalText"), lastCritical, "situation", "");
    if (mine)
      items ~= Notification("situationAssigned:" ~ mine.to!string ~ ":" ~ lastMine.to!string, "situationAssigned",
        NotificationPriority.medium, text("notification.situationAssigned", mine.to!string),
        text("notification.situationAssignedText"), lastMine, "situation", "");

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
      auto name = e.subject, templateId = e.eventType.startsWith("template.") ? e.subject : "";
      if (details.isObject) {
        if (textField(details, "name").length)
          name = textField(details, "name");
        if (textField(details, "situationTemplateId").length)
          templateId = textField(details, "situationTemplateId");
      }
      // where to look: the situation, action or rule itself, else its template
      string targetType, targetId;
      auto kind = e.eventType[0 .. max(0, e.eventType.indexOf('.'))];
      if ((kind == "situation" || kind == "action" || kind == "automationRule") && !e.eventType.endsWith(".deleted")) {
        targetType = kind == "automationRule" ? "rule" : kind;
        targetId = e.subject;
      } else if (templateId in names) {
        targetType = "template";
        targetId = templateId;
      }
      if (templateId in names && names[templateId] != name && kind != "template")
        name ~= " (" ~ names[templateId] ~ ")";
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

          quota("templates", q.templates, names.length);
          quota("rules", q.rules, repos.rules.countActive(t));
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
