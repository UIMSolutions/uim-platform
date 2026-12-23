/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Computes the notifications of the header (INotifications):
///
///   criticalResult     an observation of the last 7 days marked HH, LL or AA (high)
///   expiredMedication  a medication whose batch is out of date (medium)
///   quota              80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant    a registered tenant is suspended (Admin of the provider; low)
///   change             changes of others (24 h)
///   lockedUser         a locked account (Admin; high)
///   failedLogins       three or more failed logins in 24 h (Admin; medium)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language; the most urgent come first.
/// Names of patients are looked up here: the audit log holds only ids.
module uim.platform.health_fhir.application.services.notifications;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected HealthFhirRepositories repos;
  protected IClock clock;
  protected HealthFhirPolicy policy;

  this(HealthFhirRepositories repos, IClock clock, HealthFhirPolicy policy) {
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

    // ── clinical attention ────────────────────────────────────────────────
    string[string] patients;
    foreach (p; repos.patients.findAll(t))
      patients[p.id.value] = p.label;
    auto week = plusDays(now, -7);
    foreach (o; repos.observations.findAll(t)) {
      auto at = observedAt(o);
      if (at < week || !o.isCritical)
        continue;
      items ~= Notification("criticalResult:" ~ o.id.value ~ ":" ~ o.revision.to!string, "criticalResult",
        NotificationPriority.high, text("notification.criticalResult", patients.get(o.patientId.value, o.patientId.value)),
        text("notification.criticalResultText", o.label, observationResult(o), "@interpretation." ~ o.interpretation), at,
        "observation", o.id.value, o.patientId.value);
    }
    foreach (m; repos.medications.findAll(t))
      if (m.status != MedicationStatus.enteredInError && m.status != MedicationStatus.inactive && m.isExpiredAt(now))
        items ~= Notification("expiredMedication:" ~ m.id.value ~ ":" ~ m.expiresAt, "expiredMedication",
          NotificationPriority.medium, text("notification.expiredMedication", m.label),
          text("notification.expiredMedicationText", m.lotNumber.length ? m.lotNumber : "-", m.expiresAt),
          m.updatedAt.toStdTime, "medication", m.id.value);

    // ── recent changes of others ──────────────────────────────────────────
    size_t changes;
    foreach (e; repos.logs.findSince(t, plusDays(now, -1))) {
      if (changes >= maxChangeNotifications)
        break;
      if ((e.category != LogCategory.clinical && e.category != LogCategory.masterData) || e.createdBy == caller.user)
        continue;
      auto key = "change." ~ e.eventType;
      if (catalogText(language, key) == key)
        continue; // not a reported change
      auto details = jsonOrUndefined(e.details);
      auto name = e.subject, patientId = e.eventType.startsWith("patient.") ? e.subject : "";
      if (details.isObject) {
        if (textField(details, "name").length)
          name = textField(details, "name");
        if (textField(details, "patientId").length)
          patientId = textField(details, "patientId");
      }
      if (patientId in patients)
        name = patients[patientId];
      else
        patientId = "";
      auto deleted = e.eventType.endsWith(".deleted");
      items ~= Notification("change:" ~ e.id.value, "change", NotificationPriority.low,
        text("notification.change", catalogText(language, key), name),
        text("notification.changeText", e.createdBy.value), e.createdAt.toStdTime,
        deleted ? (patientId.length ? "patient" : "") : e.eventType[0 .. e.eventType.indexOf('.')],
        deleted ? patientId : e.subject, patientId);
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

          quota("patients", q.patients, patients.length);
          quota("records", q.records, countRecords(repos, t));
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
