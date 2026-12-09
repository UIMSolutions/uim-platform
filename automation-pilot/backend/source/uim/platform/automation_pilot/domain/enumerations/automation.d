/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive,
/// so "CAP_JAVA", "cap-java" and "capJava" name the same tech stack).
module uim.platform.automation_pilot.domain.enumerations.automation_pilot;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// Kind of a project (and of a template).
enum ProjectType : string {
  cap = "cap", /// SAP Cloud Application Programming Model
  fiori = "fiori",
  sapui5 = "sapui5",
  mobile = "mobile",
  java = "java",
  nodejs = "nodejs",
  other = "other"
}

/// Runtime framework of a project.
enum TechStack : string {
  capNodejs = "cap-nodejs",
  capJava = "cap-java",
  fioriElements = "fiori-elements",
  sapui5 = "sapui5",
  mobileServices = "mobile-services",
  springBoot = "spring-boot",
  nodejs = "nodejs",
  other = "other"
}

enum ProjectStatus : string {
  active = "active",
  archived = "archived"
}

/// Kind of a dev space (the extensions it comes with).
enum DevSpaceKind : string {
  fullStack = "fullStack", /// full-stack cloud application (CAP, Fiori)
  fiori = "fiori", /// SAP Fiori
  mobile = "mobile", /// SAP Mobile application
  java = "java", /// Java / Spring
  basic = "basic" /// basic tools only
}

/// Size of a dev space (memory and CPU).
enum DevSpaceSize : string {
  small = "small",
  medium = "medium",
  large = "large"
}

/// Lifecycle of a dev space: stopped ⇄ running; error after a failed start.
enum DevSpaceStatus : string {
  stopped = "stopped",
  running = "running",
  error_ = "error"
}

/// How a pipeline starts.
enum PipelineTrigger : string {
  manual = "manual",
  push = "push", /// a commit to the branch (webhook of the repository)
  scheduled = "scheduled" /// every intervalHours (housekeeping worker)
}

/// Stages of a pipeline, in their execution order.
enum PipelineStage : string {
  build = "build",
  test = "test",
  deploy = "deploy"
}

/// Lifecycle of a build job:
///   running → succeeded (last stage passed) | failed (a stage failed, timeout) | cancelled
enum JobStatus : string {
  running = "running",
  succeeded = "succeeded",
  failed = "failed",
  cancelled = "cancelled"
}

/// Runtime of a deployment target.
enum Platform : string {
  cloudFoundry = "cloud-foundry",
  kyma = "kyma",
  abapCloud = "abap-cloud",
  neo = "neo"
}

/// Landscape of a deployment; production releases need the Release scope
/// of a second person.
enum Landscape : string {
  development = "development",
  test = "test",
  production = "production"
}

/// Lifecycle of a deployment:
///   pending (production, awaiting the decision) → active | rejected
///   active → superseded (a newer one became active) | rolledBack
///   failed: the target refused it
/// A rollback re-activates the newest superseded deployment of the same
/// project and landscape.
enum DeploymentStatus : string {
  pending = "pending",
  active = "active",
  superseded = "superseded",
  rolledBack = "rolledBack",
  rejected = "rejected",
  failed = "failed"
}

/// BTP services a project binds.
enum ServiceKind : string {
  hana = "hana",
  xsuaa = "xsuaa",
  destination = "destination",
  connectivity = "connectivity",
  html5Repo = "html5-apps-repo",
  jobScheduler = "job-scheduler",
  eventMesh = "event-mesh",
  objectStore = "objectstore",
  other = "other"
}

enum BindingStatus : string {
  active = "active",
  inactive = "inactive",
  error_ = "error"
}

/// What Joule generates.
enum GenerationType : string {
  dataModel = "dataModel", /// CDS entities
  service = "service", /// CDS service exposing the entities
  sampleData = "sampleData", /// CSV test data
  uiPage = "uiPage", /// Fiori elements annotations
  codeFragment = "codeFragment", /// event handler
  fullApp = "fullApp" /// all of the above
}

/// Lifecycle of a generation: completed → applied | discarded; failed (no
/// usable result).
enum GenerationStatus : string {
  completed = "completed",
  applied = "applied",
  discarded = "discarded",
  failed = "failed"
}

/// Subscription plan of a tenant (default quotas).
enum TenantPlan : string {
  free = "free",
  standard = "standard",
  enterprise = "enterprise"
}

/// A suspended tenant cannot log in or call the service.
enum TenantStatus : string {
  active = "active",
  suspended = "suspended"
}

/// Urgency of a notification of the header.
enum NotificationPriority : string {
  low = "low",
  medium = "medium",
  high = "high"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens
  administration = "administration", /// users, roles, templates, tenants, log purge
  configuration = "configuration", /// projects, dev spaces, pipelines, bindings
  operation = "operation", /// jobs, deployments, generations
  system = "system" /// start, demo content, housekeeping
}

/// Jobs that are still running.
bool isFinished(JobStatus s) pure {
  return s != JobStatus.running;
}

bool isProduction(Landscape l) pure {
  return l == Landscape.production;
}

/// The stages in execution order.
enum PipelineStage[] stageOrder = [PipelineStage.build, PipelineStage.test, PipelineStage.deploy];

///
unittest {
  assert(isFinished(JobStatus.failed) && !isFinished(JobStatus.running));
  assert(isProduction(Landscape.production) && !isProduction(Landscape.test));
  assert(cast(string) TechStack.capNodejs == "cap-nodejs" && cast(string) DevSpaceStatus.error_ == "error");
}
