/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The notifications of the header (INotifications), computed from the
/// current state on request:
///
///   failedJob          the newest job of a pipeline failed (high for
///                      production pipelines, else medium)
///   longJob            a job runs longer than longJobMinutes (medium)
///   pendingDeployment  a production release awaits a decision (Release,
///                      not the requester; high)
///   devSpaceRunning    an own dev space runs (low)
///   quota              80 % of a quota of the tenant's plan used (Admin; medium)
///   suspendedTenant    a registered tenant is suspended (Admin of the provider; low)
///   change             changes of others (24 h)
///   lockedUser         a locked account (Admin)
///   failedLogins       three or more failed logins in 24 h (Admin)
///
/// Ids are stable for the same situation, so the client can keep the read
/// state; texts come in the caller's language.
module uim.platform.automation_pilot.application.services.notifications;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// Most change notifications (the newest).
enum size_t maxChangeNotifications = 20;

class NotificationService : INotifications {
  protected AplRepositories repos;
  protected IClock clock;
  protected AplPolicy policy;

  this(AplRepositories repos, IClock clock, AplPolicy policy) {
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

    Project[string] projects;
    foreach (p; repos.projects.findAll(t))
      projects[p.id.value] = p;
    string projectName(string id) {
      auto p = id in projects;
      return p is null ? id : p.name;
    }

    Pipeline[string] pipelines;
    foreach (p; repos.pipelines.findAll(t))
      pipelines[p.id.value] = p;

    // ── build jobs: the newest job per pipeline ───────────────────────────
    BuildJob[string] newest;
    auto allJobs = repos.jobs.findAll(t);
    foreach (j; allJobs) {
      auto n = j.pipelineId.value in newest;
      if (n is null || j.number > n.number)
        newest[j.pipelineId.value] = j;
    }
    foreach (j; newest.byValue) {
      auto pipeline = j.pipelineId.value in pipelines;
      auto production = pipeline !is null && pipeline.deploys && isProduction(pipeline.landscape);
      auto label = projectName(j.projectId.value) ~ (pipeline is null ? "" : " / " ~ pipeline.name);
      if (j.status == JobStatus.failed)
        items ~= Notification("failedJob:" ~ j.id.value, "failedJob", production ? NotificationPriority.high
            : NotificationPriority.medium, text("notification.failedJob", j.number.to!string, label),
          text("notification.failedJobText", j.currentStage, j.message.length ? j.message : "-"), j.finishedAt, "job",
          j.id.value, j.projectId.value);
      else if (j.isRunning && policy.longJobMinutes > 0 && plusSeconds(j.startedAt, policy.longJobMinutes * 60) <= now)
        items ~= Notification("longJob:" ~ j.id.value, "longJob", NotificationPriority.medium,
          text("notification.longJob", j.number.to!string, label, ((now - j.startedAt) / (60 * hnsecsPerSecondL))
            .to!string), text("notification.longJobText", j.currentStage, policy.jobTimeoutMinutes.to!string),
          plusSeconds(j.startedAt, policy.longJobMinutes * 60), "job", j.id.value, j.projectId.value);
    }

    // ── releases awaiting a decision ──────────────────────────────────────
    if (caller.has(releaseScope))
      foreach (d; repos.deployments.findAll(t))
        if (d.isPending && d.createdBy != caller.user)
          items ~= Notification("pendingDeployment:" ~ d.id.value, "pendingDeployment", NotificationPriority.high,
            text("notification.pendingDeployment", projectName(d.projectId.value), d.version_),
            text("notification.pendingDeploymentText", d.createdBy.value, cast(string) d.platform, d.note.length
              ? d.note : "-"), d.createdAt.toStdTime, "deployment", d.id.value, d.projectId.value);

    // ── own running dev spaces ────────────────────────────────────────────
    foreach (d; repos.devSpaces.findByReference(t, "owner", caller.user.value))
      if (d.isRunning)
        items ~= Notification("devSpaceRunning:" ~ d.id.value ~ ":" ~ d.lastStartedAt.to!string, "devSpaceRunning",
          NotificationPriority.low, text("notification.devSpaceRunning", d.name),
          text("notification.devSpaceRunningText", isoTimeText(d.lastStartedAt), policy.devSpaceAutoStopHours.to!string),
          d.lastStartedAt, "devSpace", d.id.value);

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
      if (kind == "project")
        name = projectName(e.subject);
      else if (kind == "pipeline") {
        if (auto p = e.subject in pipelines) {
          name = projectName(p.projectId.value) ~ " / " ~ p.name;
          parent = p.projectId.value;
        }
      } else if (kind == "job") {
        foreach (j; allJobs)
          if (j.id.value == e.subject) {
            auto p = j.pipelineId.value in pipelines;
            name = projectName(j.projectId.value) ~ " #" ~ j.number.to!string ~ (p is null ? "" : " (" ~ p.name ~ ")");
            parent = j.projectId.value;
          }
      } else if (kind == "deployment") {
        auto d = repos.deployments.findById(t, DeploymentId(e.subject));
        if (!d.isNull) {
          name = projectName(d.projectId.value) ~ " " ~ d.version_ ~ " · " ~ cast(string) d.landscape;
          parent = d.projectId.value;
        }
      } else if (kind == "binding" || kind == "generation")
        targetType = deleted ? "" : kind;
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

          quota("projects", q.projects, repos.projects.countAll(t));
          quota("devSpaces", q.devSpaces, repos.devSpaces.countAll(t));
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
