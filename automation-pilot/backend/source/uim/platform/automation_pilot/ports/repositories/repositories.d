/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.automation_pilot.ports.repositories.repositories;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

interface IProjectRepository : IAplRepository!(Project, ProjectId) {
}

/// Templates are referenced by projects ("templateId").
interface ITemplateRepository : IAplRepository!(ProjectTemplate, TemplateId) {
}

/// Dev spaces reference their project ("projectId") and owner ("owner").
interface IDevSpaceRepository : IAplRepository!(DevSpace, DevSpaceId) {
}

/// Pipelines, jobs, deployments, bindings and generations reference their
/// project ("projectId"); jobs also their pipeline ("pipelineId").
interface IPipelineRepository : IAplRepository!(Pipeline, PipelineId) {
}

interface IBuildJobRepository : IAplRepository!(BuildJob, BuildJobId) {
}

interface IDeploymentRepository : IAplRepository!(Deployment, DeploymentId) {
}

interface IBindingRepository : IAplRepository!(ServiceBinding, BindingId) {
}

interface IGenerationRepository : IAplRepository!(Generation, GenerationId) {
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IAplRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IAplRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IAplRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IAplRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct AplRepositories {
  IProjectRepository projects;
  ITemplateRepository templates;
  IDevSpaceRepository devSpaces;
  IPipelineRepository pipelines;
  IBuildJobRepository jobs;
  IDeploymentRepository deployments;
  IBindingRepository bindings;
  IGenerationRepository generations;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
