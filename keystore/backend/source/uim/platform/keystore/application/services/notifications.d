/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The notifications of the header (INotifications), computed from the
/// current state on request:
///
///   entryExpired      a key entry of an active keystore is past its validity (high)
///   entryExpiring     a key entry expires within certificateWarningDays
///                     (medium within a week, else low)
///   keystoreDisabled  a disabled keystore (lookups skip it; low)
///   quota             80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant   a registered tenant is suspended (Admin of the provider; low)
///   change            changes of others (24 h)
///   lockedUser        a locked account (Admin)
///   failedLogins      three or more failed logins in 24 h (Admin)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.keystore.application.services.notifications;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected KstRepositories repos;
  protected IClock clock;
  protected KstPolicy policy;

  this(KstRepositories repos, IClock clock, KstPolicy policy) {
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

    auto keystores = repos.keystores.findAll(t);
    auto entries = repos.entries.findAll(t);
    auto passwords = repos.passwords.findAll(t);
    string[string] keystoreNames, entryNames, passwordNames;
    bool[string] activeKeystores;
    foreach (k; keystores) {
      keystoreNames[k.id.value] = k.name;
      activeKeystores[k.id.value] = k.isActive;
    }
    foreach (p; passwords)
      passwordNames[p.id.value] = p.alias_;

    // ── key entries ───────────────────────────────────────────────────────
    foreach (e; entries) {
      entryNames[e.id.value] = e.alias_;
      if (!activeKeystores.get(e.keystoreId.value, false))
        continue; // disabled keystores are not handed out
      auto keystore = keystoreNames.get(e.keystoreId.value, e.keystoreId.value);
      auto status = e.statusAt(now, policy.certificateWarningDays);
      if (status == ValidityStatus.expired)
        items ~= Notification("entryExpired:" ~ e.id.value ~ ":" ~ e.validTo.to!string, "entryExpired",
          NotificationPriority.high, text("notification.entryExpired", keystore, e.alias_),
          text("notification.entryExpiredText", isoDateText(e.validTo)), e.validTo, "entry", e.id.value,
          e.keystoreId.value);
      else if (status == ValidityStatus.expiring)
        items ~= Notification("entryExpiring:" ~ e.id.value ~ ":" ~ e.validTo.to!string, "entryExpiring",
          e.daysLeft(now) <= 7 ? NotificationPriority.medium : NotificationPriority.low,
          text("notification.entryExpiring", keystore, e.alias_, e.daysLeft(now).to!string),
          text("notification.entryExpiringText", isoDateText(e.validTo)), plusDays(e.validTo,
          -policy.certificateWarningDays), "entry", e.id.value, e.keystoreId.value);
    }

    // ── disabled keystores ────────────────────────────────────────────────
    foreach (k; keystores)
      if (!k.isActive)
        items ~= Notification("keystoreDisabled:" ~ k.id.value ~ ":" ~ k.updatedAt.toStdTime.to!string,
          "keystoreDisabled", NotificationPriority.low, text("notification.keystoreDisabled", k.name),
          text("notification.keystoreDisabledText"), k.updatedAt.toStdTime, "keystore", k.id.value);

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
      auto kind = e.eventType[0 .. e.eventType.indexOf('.')];
      auto deleted = e.eventType.endsWith(".deleted");
      string name = e.subject, targetType = deleted ? "" : kind == "keyPassword" ? "password" : kind,
        targetId = e.subject;
      if (kind == "keystore")
        name = keystoreNames.get(e.subject, e.subject);
      else if (kind == "entry")
        name = entryNames.get(e.subject, e.subject);
      else if (kind == "keyPassword")
        name = passwordNames.get(e.subject, e.subject);
      if (deleted && e.details.length) {
        try {
          auto d = parseJsonString(e.details);
          foreach (member; ["name", "alias"])
            if (member in d && d[member].type == Json.Type.string)
              name = d[member].get!string;
        } catch (Exception) {
        }
      }
      items ~= Notification("change:" ~ e.id.value, "change", NotificationPriority.low,
        text("notification.change", catalogText(language, key), name),
        text("notification.changeText", isoTimeText(e.createdAt.toStdTime), e.createdBy.value),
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

          quota("keystores", q.keystores, keystores.length);
          quota("entries", q.entries, entries.length);
          quota("passwords", q.passwords, passwords.length);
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
    int rank(NotificationPriority p) {
      return p == NotificationPriority.high ? 0 : p == NotificationPriority.medium ? 1 : 2;
    }

    items.sort!((a, b) => rank(a.priority) != rank(b.priority) ? rank(a.priority) < rank(b.priority)
        : a.createdAt != b.createdAt ? a.createdAt > b.createdAt : a.id < b.id);
    return items;
  }
}
