/// The notifications of the header (INotifications), computed from the
/// current state on request:
///
///   lockedCustomer         a customer is locked by failed logins or by
///                          customer care (Support; medium)
///   customerLoginFailures  ten or more failed customer logins in 24 hours
///                          — a possible credential stuffing attack (Support; high)
///   pendingVerification    customers waiting for the e-mail verification
///                          for more than a day (Support; low)
///   outdatedConsents       customers who have to agree again to a new
///                          version of a required statement (Manage; medium)
///   inactiveProvider       an inactive identity provider with linked
///                          identities: those customers cannot log in with it
///                          (Configure; medium)
///   expiringAccount        an application expires within
///                          accountExpiryWarningDays (Configure; medium)
///   quota                  80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant        a registered tenant is suspended (Admin of the provider; low)
///   change                 changes of others (24 h)
///   lockedUser             a locked user (Admin; high)
///   failedLogins           three or more failed user logins in 24 h (Admin)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language.
module uim.platform.customer_identity.application.services.notifications;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;
/// Most single notifications of one kind (locked customers).
enum size_t maxCustomerNotifications = 10;
/// Failed customer logins in 24 hours that are reported.
enum size_t loginFailureThreshold = 10;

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
    auto since = plusDays(now, -1);
    Notification[] items;
    string text(string key, const string[] args...) {
      return renderMessage(language, key, args);
    }

    // ── customers ─────────────────────────────────────────────────────────
    auto customers = repos.customers.findAll(t);
    string[string] emails;
    foreach (c; customers)
      emails[c.id.value] = c.email;
    if (caller.has(supportScope)) {
      size_t locked;
      foreach_reverse (c; customers) {
        if (locked >= maxCustomerNotifications)
          break;
        if (c.status == CustomerStatus.locked || c.isTemporarilyLockedAt(now)) {
          auto temporary = c.status != CustomerStatus.locked;
          items ~= Notification("lockedCustomer:" ~ c.id.value ~ ":" ~ (temporary ? c.lockedUntil.to!string : "care"),
            "lockedCustomer", NotificationPriority.medium, text("notification.lockedCustomer", c.email),
            temporary ? text("notification.lockedCustomerTemporary", isoTimeText(c.lockedUntil))
            : text("notification.lockedCustomerCare", c.lockReason.length ? c.lockReason : "-"),
            c.updatedAt.toStdTime, "customer", c.id.value);
          locked++;
        }
      }
      auto failures = repos.events.findSince(t, since).filter!(e => e.action == CustomerAction.loginFailed).array;
      if (failures.length >= loginFailureThreshold)
        items ~= Notification("customerLoginFailures:" ~ isoDateText(now) ~ ":" ~ (failures.length / 10 * 10).to!string,
          "customerLoginFailures", NotificationPriority.high, text("notification.customerLoginFailures",
            failures.length.to!string), text("notification.customerLoginFailuresText"), failures[0].createdAt.toStdTime,
          "events", "");
      auto pending = customers.filter!(c => c.status == CustomerStatus.pending && c.createdAt.toStdTime < since).array;
      if (pending.length)
        items ~= Notification("pendingVerification:" ~ pending.length.to!string, "pendingVerification",
          NotificationPriority.low, text("notification.pendingVerification", pending.length.to!string),
          text("notification.pendingVerificationText"), pending[$ - 1].createdAt.toStdTime, "customers", "pending");
    }
    // ── consents ──────────────────────────────────────────────────────────
    auto statements = repos.statements.findAll(t);
    if (caller.has(manageScope))
      foreach (s; statements) {
        if (!s.required || !s.active)
          continue;
        auto outdated = repos.consents.findByReference(t, "statementId", s.id.value)
          .count!(r => r.status == ConsentStatus.granted && compareSemVer(r.statementVersion, s.version_) < 0);
        if (outdated > 0)
          items ~= Notification("outdatedConsents:" ~ s.id.value ~ ":" ~ s.version_ ~ ":" ~ outdated.to!string,
            "outdatedConsents", NotificationPriority.medium, text("notification.outdatedConsents", s.name, s.version_),
            text("notification.outdatedConsentsText", outdated.to!string), s.updatedAt.toStdTime, "statement",
            s.id.value);
      }
    // ── configuration ─────────────────────────────────────────────────────
    if (caller.has(configureScope)) {
      foreach (p; repos.providers.findAll(t)) {
        if (p.isActive)
          continue;
        auto linked = repos.identities.countByReference(t, "providerId", p.id.value);
        if (linked > 0)
          items ~= Notification("inactiveProvider:" ~ p.id.value ~ ":" ~ p.updatedAt.toStdTime.to!string,
            "inactiveProvider", NotificationPriority.medium, text("notification.inactiveProvider", p.name),
            text("notification.inactiveProviderText", linked.to!string), p.updatedAt.toStdTime, "provider", p.id.value);
      }
      if (policy.accountExpiryWarningDays > 0)
        foreach (a; repos.accounts.findAll(t))
          if (a.status == AccountStatus.active && a.expiresAt > 0 && a.expiresAt <= plusDays(now,
              policy.accountExpiryWarningDays))
            items ~= Notification("expiringAccount:" ~ a.id.value ~ ":" ~ a.expiresAt.to!string, "expiringAccount",
              NotificationPriority.medium, text(a.expiresAt <= now ? "notification.expiredAccount"
                : "notification.expiringAccount", a.name), text("notification.expiringAccountText",
                isoDateText(a.expiresAt)), min(now, a.expiresAt), "account", a.id.value);
    }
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
      auto kind = e.eventType[0 .. e.eventType.indexOf('.')];
      auto gone = e.eventType.endsWith(".deleted") || e.eventType.endsWith(".expired");
      string name = e.subject, targetType = kind, targetId = e.subject;
      switch (kind) {
      case "customer":
      case "consent":
      case "session":
      case "identity":
        name = emails.get(e.subject, e.subject);
        targetType = emails.get(e.subject, "").length ? "customer" : "";
        break;
      case "screenset":
        targetType = "screenSet";
        break;
      default:
        break;
      }
      if (gone)
        targetType = "";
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

          quota("customers", q.customers, customers.length);
          quota("identityProviders", q.identityProviders, repos.providers.countAll(t));
          quota("applications", q.applications, repos.accounts.countAll(t));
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
      auto failures = repos.logs.findSince(t, since).filter!(e => e.eventType == "login.failed").array;
      if (failures.length >= 3)
        items ~= Notification("failedLogins:" ~ isoDateText(now) ~ ":" ~ failures.length.to!string, "failedLogins",
          NotificationPriority.medium, text("notification.failedLogins", failures.length.to!string),
          text("notification.failedLoginsText"), failures[0].createdAt.toStdTime, "log", "");
    }
    items.sort!((a, b) => a.createdAt != b.createdAt ? a.createdAt > b.createdAt : a.id < b.id);
    return items;
  }
}
