/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts, totals) are passed in by the
/// engine, which computes them once per request. Password hashes are never
/// part of a row.
module uim.platform.automation_pilot.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// ISO 8601 date-time (seconds, UTC) or null for 0.
Json isoTime(long stdTime) {
  auto text = isoTimeText(stdTime);
  return text.length > 0 ? Json(text) : Json(null);
}

Json texts(const string[] values) {
  auto a = Json.emptyArray;
  foreach (v; values)
    a ~= Json(v);
  return a;
}

/// Empty text → null (optional values and references).
Json textOrNull(string value) {
  return value.length > 0 ? Json(value) : Json(null);
}

private Json auditRow(E)(const E e) {
  auto j = Json.emptyObject;
  j["id"] = e.id.value;
  j["tenantId"] = e.tenantId.value;
  j["createdAt"] = isoTime(e.createdAt.toStdTime);
  j["createdBy"] = e.createdBy.value;
  j["updatedAt"] = isoTime(e.updatedAt.toStdTime);
  j["updatedBy"] = e.updatedBy.value;
  return j;
}

private void list(ref Json j, string name, const string[] values, string separator = ", ") {
  j[name] = texts(values);
  j[name ~ "Text"] = values.join(separator);
}

// ── development ───────────────────────────────────────────────────────────

/// What a project row shows of its pipelines, jobs, bindings and deployments.
struct ProjectFacts {
  string templateName;
  long pipelines;
  long bindings;
  BuildJob lastJob;
  string productionVersion;
  long pendingReleases;
}

Json projectRow(const Project p, const ProjectFacts f) {
  auto j = auditRow(p);
  j["name"] = p.name;
  j["description"] = p.description;
  j["projectType"] = cast(string) p.projectType;
  j["techStack"] = cast(string) p.techStack;
  j["templateId"] = textOrNull(p.templateId.value);
  j["templateName"] = textOrNull(f.templateName);
  j["repository"] = textOrNull(p.repository);
  j["branch"] = p.branch;
  j["version"] = p.version_;
  j["owner"] = textOrNull(p.owner);
  j["status"] = cast(string) p.status;
  list(j, "labels", p.labels);
  j["pipelineCount"] = f.pipelines;
  j["bindingCount"] = f.bindings;
  j["lastJobId"] = textOrNull(f.lastJob.id.value);
  j["lastJobStatus"] = f.lastJob.isNull ? Json(null) : Json(cast(string) f.lastJob.status);
  j["lastJobAt"] = isoTime(f.lastJob.startedAt);
  j["productionVersion"] = textOrNull(f.productionVersion);
  j["pendingReleases"] = f.pendingReleases;
  return j;
}

Json templateRow(const ProjectTemplate t, long projects) {
  auto j = auditRow(t);
  j["name"] = t.name;
  j["description"] = t.description;
  j["projectType"] = cast(string) t.projectType;
  j["techStack"] = cast(string) t.techStack;
  j["version"] = t.version_;
  list(j, "stages", t.stages, " → ");
  list(j, "services", t.services);
  j["builtIn"] = t.builtIn;
  j["deprecated"] = t.deprecated_;
  j["projectCount"] = projects;
  return j;
}

Json devSpaceRow(const DevSpace d, string projectName, string tenant) {
  auto j = auditRow(d);
  j["name"] = d.name;
  j["projectId"] = textOrNull(d.projectId.value);
  j["projectName"] = textOrNull(projectName);
  j["owner"] = d.owner;
  j["kind"] = cast(string) d.kind;
  j["size"] = cast(string) d.size;
  j["status"] = cast(string) d.status;
  list(j, "extensions", d.extensions);
  j["builtInExtensions"] = kindExtensions(d.kind).join(", ");
  j["autoStop"] = d.autoStop;
  j["lastStartedAt"] = isoTime(d.lastStartedAt);
  j["lastStoppedAt"] = isoTime(d.lastStoppedAt);
  j["url"] = d.isRunning ? Json("https://" ~ slugOf(tenant) ~ ".eu10.applicationstudio.cloud.sap/#ws-" ~ d.id.value)
    : Json(null);
  return j;
}

Json bindingRow(const ServiceBinding b, string projectName) {
  auto j = auditRow(b);
  j["projectId"] = b.projectId.value;
  j["projectName"] = textOrNull(projectName);
  j["service"] = cast(string) b.service;
  j["plan"] = b.plan;
  j["instanceName"] = b.instanceName;
  j["status"] = cast(string) b.status;
  j["description"] = textOrNull(b.description);
  return j;
}

Json generationRow(const Generation g, string projectName) {
  auto j = auditRow(g);
  j["projectId"] = g.projectId.value;
  j["projectName"] = textOrNull(projectName);
  j["generationType"] = cast(string) g.generationType;
  j["prompt"] = g.prompt;
  j["status"] = cast(string) g.status;
  j["artifact"] = textOrNull(g.artifact);
  j["result"] = g.result;
  j["entities"] = textOrNull(g.entities);
  j["tokens"] = g.tokens;
  j["model"] = g.model;
  return j;
}

// ── delivery ──────────────────────────────────────────────────────────────

Json pipelineRow(const Pipeline p, string projectName, const BuildJob last) {
  auto j = auditRow(p);
  j["projectId"] = p.projectId.value;
  j["projectName"] = textOrNull(projectName);
  j["name"] = p.name;
  j["branch"] = p.branch;
  j["trigger"] = cast(string) p.trigger;
  j["intervalHours"] = p.intervalHours;
  list(j, "stages", p.stages, " → ");
  j["platform"] = cast(string) p.platform;
  j["landscape"] = cast(string) p.landscape;
  j["active"] = p.active;
  j["deploys"] = p.deploys;
  j["runs"] = p.runs;
  j["lastRunAt"] = isoTime(p.lastRunAt);
  j["lastJobId"] = textOrNull(last.id.value);
  j["lastJobStatus"] = last.isNull ? Json(null) : Json(cast(string) last.status);
  j["running"] = !last.isNull && last.isRunning;
  return j;
}

/// "Bookshop #12"
string jobTitle(string projectName, long number) {
  return (projectName.length ? projectName : "?") ~ " #" ~ number.to!string;
}

Json jobRow(const BuildJob b, string projectName, string pipelineName, long now) {
  auto j = auditRow(b);
  j["pipelineId"] = b.pipelineId.value;
  j["pipelineName"] = textOrNull(pipelineName);
  j["projectId"] = b.projectId.value;
  j["projectName"] = textOrNull(projectName);
  j["number"] = b.number;
  j["title"] = jobTitle(projectName, b.number);
  j["trigger"] = cast(string) b.trigger;
  j["status"] = cast(string) b.status;
  j["branch"] = b.branch;
  j["commitId"] = textOrNull(b.commitId);
  j["version"] = b.version_;
  list(j, "stages", b.stages, " → ");
  list(j, "passedStages", b.passedStages, " → ");
  j["currentStage"] = textOrNull(b.currentStage);
  j["progress"] = b.progressPercent;
  j["startedAt"] = isoTime(b.startedAt);
  j["finishedAt"] = isoTime(b.finishedAt);
  j["durationSeconds"] = b.durationMsAt(now) / 1000;
  j["message"] = textOrNull(b.message);
  j["deploymentId"] = textOrNull(b.deploymentId.value);
  return j;
}

Json deploymentRow(const Deployment d, string projectName, string jobTitle_) {
  auto j = auditRow(d);
  j["projectId"] = d.projectId.value;
  j["projectName"] = textOrNull(projectName);
  j["jobId"] = textOrNull(d.jobId.value);
  j["jobTitle"] = textOrNull(jobTitle_);
  j["platform"] = cast(string) d.platform;
  j["landscape"] = cast(string) d.landscape;
  j["version"] = d.version_;
  j["status"] = cast(string) d.status;
  j["url"] = textOrNull(d.url);
  j["note"] = textOrNull(d.note);
  j["requestedBy"] = d.createdBy.value;
  j["decidedBy"] = textOrNull(d.decidedBy);
  j["decidedAt"] = isoTime(d.decidedAt);
  j["activatedAt"] = isoTime(d.activatedAt);
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long projects;
  long devSpaces;
  long users;
}

Json tenantRow(const TenantEntry e, const TenantUsage usage) {
  auto j = auditRow(e);
  auto q = e.quota;
  j["name"] = e.name;
  j["description"] = e.description;
  j["plan"] = cast(string) e.plan;
  j["status"] = cast(string) e.status;
  j["adminUser"] = e.adminUser;
  j["adminPassword"] = Json(null); // write-only
  j["contactEmail"] = textOrNull(e.contactEmail);
  j["maxProjects"] = e.maxProjects;
  j["maxDevSpaces"] = e.maxDevSpaces;
  j["maxGenerationsPerDay"] = e.maxGenerationsPerDay;
  j["projectQuota"] = q.projects;
  j["devSpaceQuota"] = q.devSpaces;
  j["generationQuota"] = q.generationsPerDay;
  j["projects"] = usage.projects;
  j["devSpaces"] = usage.devSpaces;
  j["users"] = usage.users;
  return j;
}

Json notificationRow(const Notification n) {
  auto j = Json.emptyObject;
  j["id"] = n.id;
  j["kind"] = n.kind;
  j["priority"] = cast(string) n.priority;
  j["title"] = n.title;
  j["description"] = n.description;
  j["createdAt"] = isoTime(n.createdAt);
  j["targetType"] = textOrNull(n.targetType);
  j["targetId"] = textOrNull(n.targetId);
  j["parentId"] = textOrNull(n.parentId);
  return j;
}

Json searchHitRow(const SearchHit h) {
  auto j = Json.emptyObject;
  j["type"] = h.type;
  j["id"] = h.id;
  j["title"] = h.title;
  j["description"] = h.description;
  j["parentId"] = textOrNull(h.parentId);
  j["score"] = h.score;
  return j;
}

// ── identity and access management ────────────────────────────────────────

Json userRow(const UserAccount u, const string[] scopes, long now) {
  auto j = auditRow(u);
  j["displayName"] = u.displayName;
  j["email"] = u.email;
  j["language"] = u.language;
  j["password"] = Json(null); // write-only
  list(j, "roles", u.roles);
  list(j, "scopes", scopes);
  j["locked"] = u.locked;
  j["temporarilyLocked"] = !u.locked && u.isLockedAt(now);
  j["failedLogins"] = u.failedLogins;
  j["lastLoginAt"] = isoTime(u.lastLoginAt);
  return j;
}

Json roleRow(const Role r, long users) {
  auto j = auditRow(r);
  j["name"] = r.name;
  j["description"] = r.description;
  list(j, "scopes", r.scopes);
  j["builtIn"] = r.builtIn;
  j["userCount"] = users;
  return j;
}

Json logEntryRow(const LogEntry e) {
  auto j = auditRow(e);
  j["category"] = cast(string) e.category;
  j["severity"] = cast(string) e.severity;
  j["eventType"] = e.eventType;
  j["subject"] = e.subject;
  j["actor"] = e.createdBy.value;
  j["message"] = e.message;
  j["details"] = e.details;
  return j;
}

Json statisticsRow(const AplStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!AplStatistics) {
    static if (name == "tenantId")
      j[name] = s.tenantId.value;
    else
      j[name] = __traits(getMember, s, name);
  }
  return j;
}

///
unittest {
  UserAccount u;
  u.passwordHash = "pbkdf2-sha256$1$x$y";
  u.roles = ["Viewer"];
  auto ur = userRow(u, ["Read"], 0);
  assert(!ur.toString.canFind("pbkdf2") && ur["rolesText"].get!string == "Viewer" && ur["scopes"].length == 1);
  Project p;
  p.name = "Shop";
  BuildJob last;
  last.id = BuildJobId("j1");
  last.status = JobStatus.failed;
  auto pr = projectRow(p, ProjectFacts("", 2, 1, last, "1.0.0", 1));
  assert(pr["lastJobStatus"].get!string == "failed" && pr["productionVersion"].get!string == "1.0.0");
  assert(pr["templateId"].type == Json.Type.null_ && pr["version"].get!string == "1.0.0");
  BuildJob j;
  j.number = 7;
  j.stages = ["build", "test"];
  j.passedStages = ["build"];
  j.startedAt = 10_000_000;
  auto jr = jobRow(j, "Shop", "CI", 40_000_000);
  assert(jr["title"].get!string == "Shop #7" && jr["progress"].get!long == 50 && jr["durationSeconds"].get!long == 3);
  assert(jr["stagesText"].get!string == "build → test");
  DevSpace d;
  d.status = DevSpaceStatus.running;
  d.id = DevSpaceId("ws1");
  assert(devSpaceRow(d, "", "acme")["url"].get!string.canFind("#ws-ws1"));
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 1, 3));
  assert(tr["projectQuota"].get!long == 3 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
  Deployment dep;
  dep.createdBy = UserId("tom");
  assert(deploymentRow(dep, "Shop", "Shop #7")["requestedBy"].get!string == "tom");
  assert(resultJson(SeedResult(1, 2, 3, 4))["jobs"].get!long == 4);
}
