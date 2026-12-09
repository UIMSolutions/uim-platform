/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the development (projects, templates, dev spaces,
/// bindings, Joule), the delivery (pipelines, build jobs, deployments), the
/// tenant registry and the housekeeping.
module uim.platform.automation_pilot.ports.usecases.automation_pilot;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// Projects (Develop; archiving: Release). A new project from a template
/// gets the template's services bound and a CI pipeline with its stages.
/// Deleting one removes its pipelines, jobs, deployments, bindings and
/// generations; its dev spaces are detached.
interface IManageProjects : IManageResource!(Project, ProjectId, ProjectInput) {
}

/// Templates (read: Read, write: Admin).
interface IManageTemplates : IManageResource!(ProjectTemplate, TemplateId, TemplateInput) {
  /// Add the templates of the built-in catalog that are missing; returns the count.
  size_t loadCatalog(TenantId t, const Caller caller);
}

/// Dev spaces (Develop; changes by the owner or an administrator).
interface IManageDevSpaces : IManageResource!(DevSpace, DevSpaceId, DevSpaceInput) {
  DevSpace start(TenantId t, DevSpaceId id, const Caller caller);
  DevSpace stop(TenantId t, DevSpaceId id, const Caller caller);
}

/// Service bindings of the projects (Develop).
interface IManageBindings : IManageResource!(ServiceBinding, BindingId, BindingInput) {
}

/// Joule generations (Develop): create = generate; apply or discard.
interface IManageGenerations : IManageResource!(Generation, GenerationId, GenerationInput) {
  Generation decide(TenantId t, GenerationId id, string decision, const Caller caller);
}

/// Pipelines (Develop).
interface IManagePipelines : IManageResource!(Pipeline, PipelineId, PipelineInput) {
  /// Start a build job (Develop): the first stage runs.
  BuildJob run(TenantId t, PipelineId id, string commitId, PipelineTrigger trigger, const Caller caller);
}

/// Build jobs (read only; runner reports and cancellation: Develop).
interface IManageJobs {
  BuildJob get(TenantId t, BuildJobId id, const Caller caller);
  BuildJob[] list(TenantId t, const Caller caller);
  /// The runner reports the current stage as passed or failed.
  BuildJob report(TenantId t, BuildJobId id, string outcome, string message, const Caller caller);
  BuildJob cancel(TenantId t, BuildJobId id, string message, const Caller caller);
}

/// Deployments (read: Read). Deploy a succeeded build (Deploy; production:
/// pending until someone else with Release decides), decide, roll back
/// (Release).
interface IManageDeployments {
  Deployment get(TenantId t, DeploymentId id, const Caller caller);
  Deployment[] list(TenantId t, const Caller caller);
  Deployment deploy(DeployCommand c);
  Deployment decide(TenantId t, DeploymentId id, string decision, string note, const Caller caller);
  Deployment rollback(TenantId t, DeploymentId id, string note, const Caller caller);
}

/// The tenant registry (Admin of the provider tenant). Creating an entry
/// onboards the tenant (built-in roles, its administrator); deleting one
/// offboards it (all its data is removed).
interface IManageTenants : IManageResource!(TenantEntry, TenantEntryId, TenantInput) {
  /// The entry of a tenant (TenantEntry.init if it is not registered).
  TenantEntry entryOf(TenantId t);
  /// Is the tenant usable (not suspended)?
  bool isActive(TenantId t);
  /// The quotas of a tenant (unregistered: unlimited).
  TenantQuota quotaOf(TenantId t);
  /// Active registered tenants (worker).
  string[] activeTenants();
  /// The provider tenant.
  TenantId provider();
}

/// Periodic work of a tenant.
interface IHousekeeping {
  /// Fail build jobs beyond the timeout, stop idle dev spaces, run due
  /// scheduled pipelines and purge the audit log beyond its retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
