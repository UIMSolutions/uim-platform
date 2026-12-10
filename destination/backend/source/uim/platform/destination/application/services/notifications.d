/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The notifications of the header (INotifications), computed from the
/// current state on request:
///
///   certificateExpired   a certificate is past its validity (high if it
///                        is used, else medium)
///   certificateExpiring  a certificate expires within certificateWarningDays
///                        (medium if it is used, else low)
///   failedCheck          the last connection check of an active
///                        destination failed (medium)
///   quota                80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant      a registered tenant is suspended (Admin of the provider; low)
///   change               changes of others (24 h)
///   lockedUser           a locked account (Admin)
///   failedLogins         three or more failed logins in 24 h (Admin)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
module uim.platform.destination.application.services.notifications;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected DstRepositories repos;
  protected IClock clock;
  protected DstPolicy policy;

  this(DstRepositories repos, IClock clock, DstPolicy policy) {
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

    auto destinations = repos.destinations.findAll(t);
    auto fragments = repos.fragments.findAll(t);
    string[string] destinationNames, fragmentNames, certificateNames;
    foreach (d; destinations)
      destinationNames[d.id.value] = d.name;
    foreach (f; fragments)
      fragmentNames[f.id.value] = f.name;

    // ── certificates ──────────────────────────────────────────────────────
    foreach (c; repos.certificates.findAll(t)) {
      certificateNames[c.id.value] = c.name;
      auto users = destinations.count!(d => d.keyStoreId == c.id || d.trustStoreId == c.id)
        + fragments.count!(f => f.keyStoreId == c.id || f.trustStoreId == c.id);
      auto status = c.statusAt(now, policy.certificateWarningDays);
      if (status == CertificateStatus.expired)
        items ~= Notification("certificateExpired:" ~ c.id.value ~ ":" ~ c.validTo.to!string, "certificateExpired",
          users ? NotificationPriority.high : NotificationPriority.medium, text("notification.certificateExpired", c.name),
          text("notification.certificateExpiredText", isoDateText(c.validTo), users.to!string), c.validTo,
          "certificate", c.id.value);
      else if (status == CertificateStatus.expiring)
        items ~= Notification("certificateExpiring:" ~ c.id.value ~ ":" ~ c.validTo.to!string, "certificateExpiring",
          users ? NotificationPriority.medium : NotificationPriority.low, text("notification.certificateExpiring",
          c.name, c.daysLeft(now).to!string), text("notification.certificateExpiringText", isoDateText(c.validTo),
          users.to!string), plusDays(c.validTo, -policy.certificateWarningDays), "certificate", c.id.value);
    }

    // ── failed connection checks ──────────────────────────────────────────
    foreach (d; destinations)
      if (d.isActive && d.checkStatus == ConnectionStatus.failed)
        items ~= Notification("failedCheck:" ~ d.id.value ~ ":" ~ d.checkedAt.to!string, "failedCheck",
          NotificationPriority.medium, text("notification.failedCheck", d.name), text("notification.failedCheckText",
          decodeMessage(language, d.checkMessage)), d.checkedAt, "destination", d.id.value);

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
      string name = e.subject, targetType = deleted || kind == "import" ? "" : kind, targetId = e.subject;
      if (kind == "destination")
        name = destinationNames.get(e.subject, e.subject);
      else if (kind == "fragment")
        name = fragmentNames.get(e.subject, e.subject);
      else if (kind == "certificate")
        name = certificateNames.get(e.subject, e.subject);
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

          quota("destinations", q.destinations, destinations.length);
          quota("certificates", q.certificates, repos.certificates.countAll(t));
          quota("fragments", q.fragments, fragments.length);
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
