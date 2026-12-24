/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A solution: a multitarget application deployed in a space of the tenant.
/// Version, modules and dependencies describe what is running — an
/// operation changes them when it finishes, not when it starts.
module uim.platform.solution_lifecycle.domain.entities.mta;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

struct Mta {
  mixin TenantEntity!MtaId;

  string mtaId;
  string mtaVersion;
  string description;
  SolutionType solutionType = SolutionType.standard;
  MtaStatus status = MtaStatus.deploying;
  string statusMessage;
  MtaArchiveId archiveId;
  string namespace_;
  string spaceId;
  string extensionDescriptor; /// JSON object, optional
  MtaModule[] modules;
  string[] providedDependencies;
  string[] requiredDependencies;
  MtaOperationId lastOperationId;
  long deployedAt; /// 0 = never deployed successfully

  /// An operation is running.
  bool isBusy() const {
    return status == MtaStatus.deploying || status == MtaStatus.updating || status == MtaStatus.deleting;
  }

  /// Something is running (it may be updated or undeployed at the moment).
  bool isRunning() const {
    return deployedAt > 0;
  }

  /// Other tenants can subscribe right now.
  bool isOffered() const {
    return solutionType == SolutionType.provided && status == MtaStatus.deployed;
  }

  /// The same application: MTA id, namespace and space identify a solution in a tenant.
  bool isSameAs(string mtaId, string namespace_, string spaceId) const {
    return this.mtaId == mtaId && this.namespace_ == namespace_ && this.spaceId == spaceId;
  }

  void validate() const {
    requireMtaId(mtaId);
    requireVersion(mtaVersion);
    if (spaceId.length)
      requireId(spaceId, "spaceId");
    if (namespace_.length)
      requireId(namespace_, "namespace");
    requireMaxLength(statusMessage, 1000, "statusMessage");
  }
}

///
unittest {
  Mta m;
  assert(m.isBusy && !m.isRunning && !m.isOffered);
  m.solutionType = SolutionType.provided;
  m.status = MtaStatus.deployed;
  m.deployedAt = 5;
  assert(m.isOffered && m.isRunning && !m.isBusy);
}
