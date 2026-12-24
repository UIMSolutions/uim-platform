/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Solutions and subscriptions (IManageSolutions) and their asynchronous
/// operations (IFollowOperations).
///
/// Starting an operation records it (queued) and marks its target busy. The
/// worker — or a poll — advances it step by step through the deployment
/// gateway. Only when it finishes the target changes: version, modules and
/// archive of a solution; an undeployed solution and an ended subscription
/// are removed. When it fails the target keeps what it had and is marked
/// failed; when it is aborted the target gets its previous state back.
module uim.platform.solution_lifecycle.application.usecases.solutions;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

class SolutionLifecycleUseCase : SolutionLifecycleInteractor, IManageSolutions, IFollowOperations {
  protected IDeploymentGateway gateway;
  private bool[string] advancing; /// operations being advanced (a poll must not overtake the worker)

  this(SolutionLifecycleRepositories repos, IClock clock, IAuditTrail audit, ISolutionLifecycleUnitOfWork unitOfWork, SolutionLifecyclePolicy policy,
    IDeploymentGateway gateway) {
    super(repos, clock, audit, unitOfWork, policy);
    this.gateway = gateway;
  }

  // ── reading ─────────────────────────────────────────────────────────────

  Mta getSolution(TenantId t, MtaId id, const Caller caller) {
    caller.require(readScope);
    return repos.solutions.findById(t, id).required("solution", id.value);
  }

  Mta[] listSolutions(TenantId t, const Caller caller) {
    caller.require(readScope);
    return repos.solutions.findAll(t);
  }

  MtaSubscription getSubscription(TenantId t, MtaSubscriptionId id, const Caller caller) {
    caller.require(readScope);
    return repos.subscriptions.findById(t, id).required("subscription", id.value);
  }

  MtaSubscription[] listSubscriptions(TenantId t, const Caller caller) {
    caller.require(readScope);
    return repos.subscriptions.findAll(t);
  }

  Mta[] listProvided(TenantId t, const Caller caller) {
    caller.require(readScope);
    Mta[] offers;
    foreach (other; knownTenants)
      if (other != t && isUsable(other))
        offers ~= repos.solutions.findByReference(other, "solutionType", cast(string) SolutionType.provided)
          .filter!(m => m.isOffered).array;
    return offers;
  }

  size_t countSubscribers(TenantId t, MtaId id) {
    return subscriptionsOf(t, id).length;
  }

  MtaOperation get(TenantId t, MtaOperationId id, const Caller caller) {
    caller.require(readScope);
    return repos.operations.findById(t, id).required("operation", id.value);
  }

  MtaOperation[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return newestFirst(repos.operations.findAll(t));
  }

  // ── solutions ───────────────────────────────────────────────────────────

  MtaOperation deploy(DeployRequest r) {
    r.caller.require(deployScope);
    auto t = r.tenantId;
    auto archive = archiveOf(t, r.archiveId);
    auto space = r.spaceId.strip;
    requireExtension(r.extensionDescriptor, archive.mtaId);
    Mta m;
    foreach (e; repos.solutions.findByReference(t, "mtaId", archive.mtaId))
      if (e.isSameAs(archive.mtaId, archive.namespace_, space)) {
        requireIdle(e);
        if (e.isRunning)
          throw SolutionLifecycleException.conflict("rule.solutionExists", e.mtaId);
        m = e; // the first deployment failed: repeat it
      }
    auto previous = m.isNull ? "" : cast(string) m.status;
    if (m.isNull) {
      requireQuota(t, tenantQuotaOf(t).solutions, repos.solutions.countAll(t), "rule.quotaSolutions");
      stampCreated!(Mta, MtaId)(m, t, r.caller.user, newResourceId(), nextTime);
      m.mtaId = archive.mtaId;
      m.namespace_ = archive.namespace_;
      m.spaceId = space;
    }
    m.solutionType = parseDomainEnumOr!SolutionType(r.solutionType, SolutionType.standard, "solutionType");
    m.mtaVersion = archive.mtaVersion; // nothing runs yet: show what is coming
    m.description = archive.description;
    m.archiveId = archive.id;
    return startSolution(m, OperationType.deploy, archive, r.extensionDescriptor.strip, previous, r.caller);
  }

  MtaOperation update(UpdateMtaRequest r) {
    r.caller.require(deployScope);
    auto m = getSolution(r.tenantId, MtaId(r.id), r.caller);
    requireIdle(m);
    auto archive = archiveOf(r.tenantId, r.archiveId);
    if (archive.mtaId != m.mtaId || archive.namespace_ != m.namespace_)
      throw SolutionLifecycleException.ruleViolation("rule.updateOtherMta", archive.mtaId, m.mtaId);
    requireExtension(r.extensionDescriptor, archive.mtaId);
    return startSolution(m, m.isRunning ? OperationType.update : OperationType.deploy, archive,
      r.extensionDescriptor.strip, cast(string) m.status, r.caller);
  }

  MtaOperation undeploy(TenantId t, MtaId id, const Caller caller) {
    caller.require(manageScope);
    auto m = getSolution(t, id, caller);
    requireIdle(m);
    auto users = countSubscribers(t, id);
    if (users > 0)
      throw SolutionLifecycleException.ruleViolation("rule.solutionSubscribed", m.mtaId, users.to!string);
    return startSolution(m, OperationType.undeploy, MtaArchive.init, "", cast(string) m.status, caller);
  }

  // ── subscriptions ───────────────────────────────────────────────────────

  MtaOperation subscribe(SubscribeRequest r) {
    r.caller.require(deployScope);
    auto t = r.tenantId;
    auto provider = r.providerTenantId.strip;
    requireId(provider, "providerTenantId");
    auto mtaId = r.providerMtaId.strip;
    requireMtaId(mtaId, "providerMtaId");
    if (provider == t.value)
      throw SolutionLifecycleException.ruleViolation("rule.ownSolution");
    requireExtension(r.extensionDescriptor, mtaId);
    auto offer = offerOf(TenantId(provider), mtaId, r.providerSpaceId.strip);
    if (offer.isNull)
      throw SolutionLifecycleException.ruleViolation("rule.notProvided", mtaId, provider);
    MtaSubscription s;
    foreach (e; repos.subscriptions.findByReference(t, "mtaId", mtaId))
      if (e.providerTenantId.value == provider && e.providerSolutionId == offer.id) {
        if (e.isInUse)
          throw SolutionLifecycleException.conflict("rule.alreadySubscribed", mtaId, provider);
        s = e; // the first subscription failed: repeat it
      }
    requireQuota(t, tenantQuotaOf(t).subscriptions, repos.subscriptions.findAll(t).count!(e => e.isInUse),
      "rule.quotaSubscriptions");
    auto previous = s.isNull ? "" : cast(string) s.status;
    if (s.isNull) {
      stampCreated!(MtaSubscription, MtaSubscriptionId)(s, t, r.caller.user, newResourceId(), nextTime);
      s.mtaId = mtaId;
      s.providerTenantId = TenantId(provider);
      s.providerSolutionId = offer.id;
      s.providerSpaceId = offer.spaceId;
    }
    s.mtaVersion = offer.mtaVersion;
    s.extensionDescriptor = r.extensionDescriptor.strip;
    return startSubscription(s, OperationType.subscribe, previous, r.caller);
  }

  MtaOperation unsubscribe(TenantId t, MtaSubscriptionId id, const Caller caller) {
    caller.require(manageScope);
    auto s = getSubscription(t, id, caller);
    if (s.isBusy)
      throw SolutionLifecycleException.ruleViolation("rule.solutionBusy", s.mtaId);
    return startSubscription(s, OperationType.unsubscribe, cast(string) s.status, caller);
  }

  // ── operations ──────────────────────────────────────────────────────────

  MtaOperation poll(TenantId t, MtaOperationId id, const Caller caller) {
    caller.require(deployScope);
    return advance(get(t, id, caller));
  }

  MtaOperation abort(TenantId t, MtaOperationId id, const Caller caller) {
    caller.require(deployScope);
    auto o = get(t, id, caller);
    if (!o.isActive || o.id.value in advancing)
      throw SolutionLifecycleException.ruleViolation("rule.operationEnded", id.value);
    gateway.cancel(o);
    end(o, OperationStatus.aborted, "Aborted by " ~ caller.user.value, caller.user);
    return o;
  }

  size_t advanceAll(TenantId t) {
    size_t n;
    foreach (o; repos.operations.findActive(t)) {
      advance(o);
      n++;
    }
    return n;
  }

  // ── helpers ─────────────────────────────────────────────────────────────

  /// One step of an active operation.
  private MtaOperation advance(MtaOperation o) {
    if (!o.isActive || o.id.value in advancing)
      return o;
    advancing[o.id.value] = true;
    scope (exit)
      advancing.remove(o.id.value);
    auto problem = obstacleOf(o);
    if (problem.length) {
      end(o, OperationStatus.failed, problem, o.createdBy);
      return o;
    }
    DeploymentStep s;
    try
      s = gateway.step(o, modulesOf(o));
    catch (Exception e)
      s.error = e.msg.length ? e.msg : "The deployment gateway failed";
    if (s.error.length) {
      end(o, OperationStatus.failed, s.error, o.createdBy);
      return o;
    }
    o.progressPercent = clamp(s.progressPercent, o.progressPercent, 100);
    o.progressMessage = s.message;
    o.log(s.message, now);
    if (s.finished)
      end(o, OperationStatus.finished, "Finished", o.createdBy);
    else {
      o.status = OperationStatus.running;
      stampUpdated(o, o.createdBy, now);
      repos.operations.save(o);
    }
    return o;
  }

  /// Why an operation cannot go on ("" = it can): its archive, target or provider is gone.
  private string obstacleOf(const MtaOperation o) {
    final switch (o.operationType) {
    case OperationType.deploy:
    case OperationType.update:
      return repos.archives.existsById(o.tenantId, o.archiveId) ? "" : "The archive no longer exists";
    case OperationType.subscribe:
      auto s = repos.subscriptions.findById(o.tenantId, o.subscriptionId);
      if (s.isNull)
        return "The subscription no longer exists";
      auto offer = repos.solutions.findById(s.providerTenantId, s.providerSolutionId);
      return offer.isNull || !offer.isRunning || offer.status == MtaStatus.deleting ? "The provider no longer offers the solution" : "";
    case OperationType.undeploy:
    case OperationType.unsubscribe:
      return "";
    }
  }

  /// The modules an operation works on: those of the archive, or those that run.
  private MtaModule[] modulesOf(const MtaOperation o) {
    if (!o.archiveId.isNull)
      return repos.archives.findById(o.tenantId, o.archiveId).modules;
    return o.solutionId.isNull ? null : repos.solutions.findById(o.tenantId, o.solutionId).modules;
  }

  /// End an operation and apply its effect on the target.
  private void end(ref MtaOperation o, OperationStatus result, string message, UserId actor) @trusted {
    auto at = now;
    o.close(result, message, at);
    stampUpdated(o, actor, at);
    batch(() {
      repos.operations.save(o);
      if (isSubscriptionOperation(o.operationType))
        endSubscription(o, at);
      else
        endSolution(o, at);
    });
    auto subscription = isSubscriptionOperation(o.operationType);
    auto data = Json(["name": Json(o.mtaId ~ " " ~ o.mtaVersion), "operationId": Json(o.id.value),
      "operationType": Json(cast(string) o.operationType)]);
    if (result == OperationStatus.finished)
      emit(finishedEvent(o.operationType), o.tenantId, actor, subscription ? o.subscriptionId.value : o.solutionId.value, data);
    else {
      data["message"] = message;
      emit(result == OperationStatus.failed ? "operation.failed" : "operation.aborted", o.tenantId, actor, o.id.value, data);
    }
  }

  private static string finishedEvent(OperationType type) pure {
    final switch (type) {
    case OperationType.deploy:
      return "solution.deployed";
    case OperationType.update:
      return "solution.updated";
    case OperationType.undeploy:
      return "solution.undeployed";
    case OperationType.subscribe:
      return "subscription.subscribed";
    case OperationType.unsubscribe:
      return "subscription.unsubscribed";
    }
  }

  private void endSolution(const MtaOperation o, long at) {
    auto m = repos.solutions.findById(o.tenantId, o.solutionId);
    if (m.isNull)
      return;
    if (o.status == OperationStatus.finished && o.operationType == OperationType.undeploy) {
      repos.solutions.removeById(o.tenantId, m.id);
      return;
    }
    m.statusMessage = "";
    if (o.status == OperationStatus.finished) {
      auto a = repos.archives.findById(o.tenantId, o.archiveId);
      m.archiveId = a.id;
      m.mtaVersion = a.mtaVersion;
      m.description = a.description;
      m.modules = gateway.deployedModules(o, a.modules);
      m.providedDependencies = a.providedDependencies;
      m.requiredDependencies = a.requiredDependencies;
      m.extensionDescriptor = o.extensionDescriptor;
      m.deployedAt = at;
      m.status = MtaStatus.deployed;
    } else if (o.status == OperationStatus.aborted && m.isRunning)
      m.status = domainEnumOr!MtaStatus(o.previousStatus, MtaStatus.deployed);
    else {
      m.status = MtaStatus.failed;
      m.statusMessage = o.errorMessage;
    }
    stampUpdated(m, o.updatedBy, at);
    repos.solutions.save(m);
  }

  private void endSubscription(const MtaOperation o, long at) {
    auto s = repos.subscriptions.findById(o.tenantId, o.subscriptionId);
    if (s.isNull)
      return;
    if (o.status == OperationStatus.finished && o.operationType == OperationType.unsubscribe) {
      repos.subscriptions.removeById(o.tenantId, s.id);
      return;
    }
    s.statusMessage = "";
    if (o.status == OperationStatus.finished) {
      s.mtaVersion = repos.solutions.findById(s.providerTenantId, s.providerSolutionId).mtaVersion;
      s.subscribedAt = at;
      s.status = SubscriptionStatus.subscribed;
    } else if (o.status == OperationStatus.aborted && s.subscribedAt > 0)
      s.status = domainEnumOr!SubscriptionStatus(o.previousStatus, SubscriptionStatus.subscribed);
    else {
      s.status = SubscriptionStatus.failed;
      s.statusMessage = o.errorMessage;
    }
    stampUpdated(s, o.updatedBy, at);
    repos.subscriptions.save(s);
  }

  private MtaOperation newOperation(TenantId t, OperationType type, string mtaId, string mtaVersion, string previousStatus,
    const Caller caller) {
    MtaOperation o;
    stampCreated!(MtaOperation, MtaOperationId)(o, t, caller.user, newResourceId(), nextTime);
    o.operationType = type;
    o.mtaId = mtaId;
    o.mtaVersion = mtaVersion;
    o.previousStatus = previousStatus;
    o.startedAt = now;
    o.progressMessage = "Queued";
    o.log("Queued by " ~ caller.user.value, o.startedAt);
    return o;
  }

  private MtaOperation startSolution(Mta m, OperationType type, const MtaArchive archive, string extension,
    string previousStatus, const Caller caller) {
    auto o = newOperation(m.tenantId, type, m.mtaId, archive.isNull ? m.mtaVersion : archive.mtaVersion, previousStatus, caller);
    o.solutionId = m.id;
    o.archiveId = archive.id;
    o.previousVersion = m.isRunning ? m.mtaVersion : "";
    o.extensionDescriptor = extension;
    m.status = busyStatusOf(type);
    m.statusMessage = "";
    m.lastOperationId = o.id;
    m.validate();
    stampUpdated(m, caller.user, now);
    batch(() { repos.operations.save(o); repos.solutions.save(m); });
    started("solution", o, m.id.value, caller);
    return o;
  }

  private MtaOperation startSubscription(MtaSubscription s, OperationType type, string previousStatus, const Caller caller) {
    auto o = newOperation(s.tenantId, type, s.mtaId, s.mtaVersion, previousStatus, caller);
    o.subscriptionId = s.id;
    o.extensionDescriptor = type == OperationType.subscribe ? s.extensionDescriptor : "";
    s.status = type == OperationType.subscribe ? SubscriptionStatus.subscribing : SubscriptionStatus.unsubscribing;
    s.statusMessage = "";
    s.lastOperationId = o.id;
    s.validate();
    stampUpdated(s, caller.user, now);
    batch(() { repos.operations.save(o); repos.subscriptions.save(s); });
    started("subscription", o, s.id.value, caller);
    return o;
  }

  private void started(string prefix, const MtaOperation o, string subject, const Caller caller) {
    emit(prefix ~ "." ~ cast(string) o.operationType ~ "Started", o.tenantId, caller.user, subject,
      Json(["name": Json(o.mtaId ~ " " ~ o.mtaVersion), "operationId": Json(o.id.value)]));
  }

  private MtaArchive archiveOf(TenantId t, string id) {
    requireText(id, "archiveId");
    return repos.archives.findById(t, MtaArchiveId(id.strip)).required("archive", id);
  }

  /// The solution a tenant offers under the MTA id (in the space, if given).
  private Mta offerOf(TenantId provider, string mtaId, string spaceId) {
    if (!isUsable(provider))
      return Mta.init;
    foreach (m; repos.solutions.findByReference(provider, "mtaId", mtaId))
      if (m.isOffered && (spaceId.length == 0 || m.spaceId == spaceId))
        return m;
    return Mta.init;
  }

  private static void requireIdle(const Mta m) {
    if (m.isBusy)
      throw SolutionLifecycleException.ruleViolation("rule.solutionBusy", m.mtaId);
  }

  private static void requireQuota(TenantId t, long limit, size_t used, string rule) {
    if (TenantQuota.exceeded(limit, used))
      throw SolutionLifecycleException.ruleViolation(rule, t.value, limit.to!string);
  }
}
