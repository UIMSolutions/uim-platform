/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The integration content and its operation:
///
///   packages       unique names; released → webhook package.released;
///                  deleting one deletes its flows and mappings (refused
///                  while one of its flows is deployed)
///   flows          belong to a package; the plan limits their number;
///                  deploy / undeploy (Operate); send processes one message
///                  with a started flow and logs it (message monitor)
///   mappings       belong to a package; deleting a mapping used by a flow
///                  is refused
///   API proxies    unique base paths (among the proxies not retired); the
///                  lifecycle draft → published → deprecated → retired; the
///                  plan limits their number; live or bundled proxies cannot
///                  be deleted
///   API products   bundle existing proxies; a published product needs live proxies
///   queues         an optional dead message queue; purge and publish (Operate)
///   subscriptions  route matching topics into a queue
///   partners       trading partners of the B2B integration
///   messages       retry and cancel failed messages (Operate), delete (Configure)
///   webhooks       subscribed events; test deliveries
///   accounts       service accounts with hashed secrets (Configure)
module uim.platform.integration_suite.application.usecases.integration;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// Largest payload of a message or an event (characters).
enum size_t maxPayloadLength = 1_048_576;

/// Read access for every resource of this module.
private mixin template ReadScoped(TEntity, TId) {
  override TEntity get(TenantId t, TId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override TEntity[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

// ── integration content ──────────────────────────────────────────────────

class ManagePackagesUseCase : ResourceInteractor!(IntegrationPackage, IntegrationPackageId, PackageInput), IManagePackages {
  protected WebhookDispatcher webhooks;

  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy,
    WebhookDispatcher webhooks) {
    super(repos, clock, audit, unitOfWork, policy);
    this.webhooks = webhooks;
  }

  mixin ReadScoped!(IntegrationPackage, IntegrationPackageId);

  protected override IIsuRepository!(IntegrationPackage, IntegrationPackageId) store() {
    return repos.packages;
  }

  protected override string term() {
    return "package";
  }

  protected override string eventPrefix() {
    return "package";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override PackageInput toInput(const IntegrationPackage e) {
    return PackageInput(e.name, e.shortText, e.description, e.version_, e.vendor, e.category, e.tags.dup,
      cast(string) e.status);
  }

  protected override void fromInput(TenantId t, ref IntegrationPackage e, PackageInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.shortText = i.shortText.strip;
    e.description = i.description.strip;
    e.version_ = normalizeVersion(i.version_);
    e.vendor = i.vendor.strip;
    e.category = i.category.strip;
    e.tags = cleanList(i.tags);
    e.status = parseDomainEnumOr!PackageStatus(i.status, PackageStatus.draft, "status");
  }

  protected override void beforeSave(TenantId t, ref IntegrationPackage e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.packages.findAll(t), e, "package");
    if (e.status == PackageStatus.released && (creating || changed.canFind("status")))
      webhooks.dispatch(t, "package.released", Json([
          "package": Json(e.id.value), "name": Json(e.name), "version": Json(e.version_)
        ]));
  }

  protected override Json beforeRemove(TenantId t, const IntegrationPackage e, const Caller caller) {
    auto flows = repos.flows.findByReference(t, "packageId", e.id.value);
    foreach (f; flows)
      if (f.runtimeStatus != RuntimeStatus.notDeployed)
        throw IsuException.ruleViolation("rule.packageHasDeployedFlows", e.id.value, f.id.value);
    auto removedFlows = repos.flows.removeByReference(t, "packageId", e.id.value);
    auto removedMappings = repos.mappings.removeByReference(t, "packageId", e.id.value);
    return Json(["flows": Json(removedFlows), "mappings": Json(removedMappings)]);
  }
}

class ManageFlowsUseCase : ResourceInteractor!(IntegrationFlow, IntegrationFlowId, FlowInput), IManageFlows {
  protected WebhookDispatcher webhooks;

  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy,
    WebhookDispatcher webhooks) {
    super(repos, clock, audit, unitOfWork, policy);
    this.webhooks = webhooks;
  }

  mixin ReadScoped!(IntegrationFlow, IntegrationFlowId);

  protected override IIsuRepository!(IntegrationFlow, IntegrationFlowId) store() {
    return repos.flows;
  }

  protected override string term() {
    return "flow";
  }

  protected override string eventPrefix() {
    return "flow";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override string[] immutableAttributes() {
    return ["packageId"];
  }

  protected override FlowInput toInput(const IntegrationFlow e) {
    return FlowInput(e.packageId, e.name, e.description, e.version_, cast(string) e.direction,
      cast(string) e.senderAdapter, e.senderEndpoint, cast(string) e.receiverAdapter, e.receiverEndpoint, e.mappingId,
      e.steps.dup, e.timeoutSeconds);
  }

  protected override void fromInput(TenantId t, ref IntegrationFlow e, FlowInput i, bool creating, const Caller caller) {
    e.packageId = packageOf(t, i.packageId).id.value;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.version_ = normalizeVersion(i.version_);
    e.direction = parseDomainEnumOr!FlowDirection(i.direction, FlowDirection.outbound, "direction");
    e.senderAdapter = parseDomainEnumOr!AdapterType(i.senderAdapter, AdapterType.http_, "senderAdapter");
    e.senderEndpoint = i.senderEndpoint.strip;
    e.receiverAdapter = parseDomainEnumOr!AdapterType(i.receiverAdapter, AdapterType.http_, "receiverAdapter");
    e.receiverEndpoint = i.receiverEndpoint.strip;
    e.mappingId = i.mappingId.strip;
    if (e.mappingId.length)
      mappingOf(t, e.mappingId);
    e.steps = cleanList(i.steps);
    e.timeoutSeconds = i.timeoutSeconds;
  }

  protected override void beforeSave(TenantId t, ref IntegrationFlow e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.flows.findAll(t), e, "flow");
    if (creating) {
      auto limit = tenantQuotaOf(t).flows;
      if (TenantQuota.exceeded(limit, repos.flows.countAll(t)))
        throw IsuException.ruleViolation("rule.quotaFlows", t.value, limit.to!string);
    }
  }

  protected override Json beforeRemove(TenantId t, const IntegrationFlow e, const Caller caller) {
    if (e.runtimeStatus == RuntimeStatus.started)
      throw IsuException.ruleViolation("rule.flowDeployed", e.id.value);
    return Json(["messages": Json(repos.messages.countByReference(t, "flowId", e.id.value))]);
  }

  IntegrationFlow deploy(TenantId t, IntegrationFlowId id, const Caller caller) {
    caller.require(operateScope);
    auto f = get(t, id, caller);
    auto blocker = deploymentBlocker(f, packageOf(t, f.packageId));
    if (blocker[0].length)
      throw IsuException.ruleViolation(blocker[0], blocker[1 .. $]);
    MessageMapping mapping;
    if (f.mappingId.length)
      mapping = repos.mappings.findById(t, MessageMappingId(f.mappingId));
    auto failure = deploymentFailure(f, mapping);
    auto at = now;
    f.deployedAt = at;
    f.deployedBy = caller.user.value;
    if (failure.length) {
      f.runtimeStatus = RuntimeStatus.error_;
      f.deploymentError = failure;
    } else {
      f.runtimeStatus = RuntimeStatus.started;
      f.deployedVersion = f.version_;
      f.deploymentError = "";
    }
    stampUpdated(f, caller.user, at);
    repos.flows.save(f);
    auto event = failure.length ? "flow.deploymentFailed" : "flow.deployed";
    auto data = Json(["flow": Json(f.id.value), "name": Json(f.name), "version": Json(f.version_),
      "error": Json(failure)]);
    emit(event, t, caller.user, f.id.value, data);
    webhooks.dispatch(t, event, data);
    return f;
  }

  IntegrationFlow undeploy(TenantId t, IntegrationFlowId id, const Caller caller) {
    caller.require(operateScope);
    auto f = get(t, id, caller);
    if (f.runtimeStatus == RuntimeStatus.notDeployed)
      throw IsuException.ruleViolation("rule.flowNotDeployed", f.id.value);
    f.runtimeStatus = RuntimeStatus.notDeployed;
    f.deployedVersion = "";
    f.deploymentError = "";
    stampUpdated(f, caller.user, now);
    repos.flows.save(f);
    auto data = Json(["flow": Json(f.id.value), "name": Json(f.name)]);
    emit("flow.undeployed", t, caller.user, f.id.value, data);
    webhooks.dispatch(t, "flow.undeployed", data);
    return f;
  }

  MessageLog send(SendMessageCommand c) {
    return process(c, MessageLog.init);
  }

  /// Process a message; retryOf: the failed message this one retries (or init).
  MessageLog process(SendMessageCommand c, MessageLog retryOf) {
    c.caller.require(operateScope);
    auto t = c.tenantId;
    auto f = get(t, IntegrationFlowId(c.flowId.strip), c.caller);
    if (!f.isStarted)
      throw IsuException.ruleViolation("rule.flowNotStarted", f.id.value);
    requireMaxLength(c.payload, maxPayloadLength, "payload");
    auto limit = tenantQuotaOf(t).messagesPerDay;
    if (TenantQuota.exceeded(limit, repos.messages.countSince(t, plusDays(now, -1))))
      throw IsuException.ruleViolation("rule.quotaMessages", t.value, limit.to!string);
    MessageMapping mapping;
    if (f.mappingId.length)
      mapping = repos.mappings.findById(t, MessageMappingId(f.mappingId));
    auto outcome = processMessage(f, mapping, c.payload, retryOf.isNull ? 1 : retryOf.attempt + 1);

    MessageLog m;
    stampCreated!(MessageLog, MessageLogId)(m, t, c.caller.user, newResourceId(), nextTime);
    m.flowId = f.id.value;
    m.flowVersion = f.deployedVersion;
    m.status = outcome.status;
    m.sender = c.sender.strip.length ? c.sender.strip : c.caller.user.value;
    m.receiver = f.receiverEndpoint;
    m.correlationId = c.correlationId.strip;
    m.sizeBytes = cast(long) c.payload.length;
    m.durationMs = outcome.durationMs;
    m.error = outcome.error;
    m.payload = outcome.status == MessageStatus.failed ? c.payload : "";
    m.channel = c.channel.strip.length ? c.channel.strip : "api";
    m.processedAt = toStdTime(m.createdAt);
    if (!retryOf.isNull) {
      m.retryOf = retryOf.id.value;
      m.attempt = retryOf.attempt + 1;
      if (m.correlationId.length == 0)
        m.correlationId = retryOf.correlationId;
    }
    m.validate();
    batch(() {
      repos.messages.save(m);
      if (!retryOf.isNull) {
        retryOf.status = MessageStatus.retried;
        retryOf.retriedBy = m.id.value;
        retryOf.payload = "";
        stampUpdated(retryOf, c.caller.user, now);
        repos.messages.save(retryOf);
      }
    });
    auto event = m.status == MessageStatus.failed ? "message.failed" : "message.completed";
    auto data = Json(["message": Json(m.id.value), "flow": Json(f.id.value), "status": Json(cast(string) m.status),
      "correlationId": Json(m.correlationId), "error": Json(m.error)]);
    emit(event, t, c.caller.user, m.id.value, data);
    webhooks.dispatch(t, event, data);
    return m;
  }
}

class ManageMappingsUseCase : ResourceInteractor!(MessageMapping, MessageMappingId, MappingInput), IManageMappings {
  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  mixin ReadScoped!(MessageMapping, MessageMappingId);

  protected override IIsuRepository!(MessageMapping, MessageMappingId) store() {
    return repos.mappings;
  }

  protected override string term() {
    return "mapping";
  }

  protected override string eventPrefix() {
    return "mapping";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override string[] immutableAttributes() {
    return ["packageId"];
  }

  protected override MappingInput toInput(const MessageMapping e) {
    return MappingInput(e.packageId, e.name, e.description, e.version_, cast(string) e.status,
      cast(string) e.sourceStandard, cast(string) e.targetStandard, e.sourceSchema, e.targetSchema, e.mappingExpression);
  }

  protected override void fromInput(TenantId t, ref MessageMapping e, MappingInput i, bool creating, const Caller caller) {
    e.packageId = packageOf(t, i.packageId).id.value;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.version_ = normalizeVersion(i.version_);
    e.status = parseDomainEnumOr!MappingStatus(i.status, MappingStatus.draft, "status");
    e.sourceStandard = parseDomainEnumOr!B2bStandard(i.sourceStandard, B2bStandard.xml, "sourceStandard");
    e.targetStandard = parseDomainEnumOr!B2bStandard(i.targetStandard, B2bStandard.json, "targetStandard");
    e.sourceSchema = i.sourceSchema.strip;
    e.targetSchema = i.targetSchema.strip;
    e.mappingExpression = i.mappingExpression;
  }

  protected override void beforeSave(TenantId t, ref MessageMapping e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.mappings.findAll(t), e, "mapping");
  }

  protected override Json beforeRemove(TenantId t, const MessageMapping e, const Caller caller) {
    auto users = repos.flows.findByReference(t, "mappingId", e.id.value);
    if (users.length)
      throw IsuException.ruleViolation("rule.mappingInUse", e.id.value, users[0].id.value);
    return Json.emptyObject;
  }
}

// ── API management ───────────────────────────────────────────────────────

class ManageApiProxiesUseCase : ResourceInteractor!(ApiProxy, ApiProxyId, ApiProxyInput), IManageApiProxies {
  protected WebhookDispatcher webhooks;

  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy,
    WebhookDispatcher webhooks) {
    super(repos, clock, audit, unitOfWork, policy);
    this.webhooks = webhooks;
  }

  mixin ReadScoped!(ApiProxy, ApiProxyId);

  private ApiStatus previous = ApiStatus.draft; /// status before the change being saved

  protected override IIsuRepository!(ApiProxy, ApiProxyId) store() {
    return repos.apiProxies;
  }

  protected override string term() {
    return "apiProxy";
  }

  protected override string eventPrefix() {
    return "api";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override ApiProxyInput toInput(const ApiProxy e) {
    return ApiProxyInput(e.name, e.title, e.description, e.version_, e.basePath, e.targetEndpoint, e.policies.dup,
      e.tags.dup, cast(string) e.status);
  }

  protected override void fromInput(TenantId t, ref ApiProxy e, ApiProxyInput i, bool creating, const Caller caller) {
    previous = creating ? ApiStatus.draft : e.status;
    e.name = i.name.strip;
    e.title = i.title.strip;
    e.description = i.description.strip;
    e.version_ = normalizeVersion(i.version_);
    e.basePath = normalizeBasePath(i.basePath);
    e.targetEndpoint = i.targetEndpoint.strip;
    string[] policies;
    foreach (p; cleanList(i.policies))
      policies ~= cast(string) parseDomainEnum!PolicyType(p, "policies");
    e.policies = policies;
    e.tags = cleanList(i.tags);
    e.status = parseDomainEnumOr!ApiStatus(i.status, ApiStatus.draft, "status");
  }

  protected override void beforeSave(TenantId t, ref ApiProxy e, bool creating, const string[] changed,
    const Caller caller) {
    auto all = repos.apiProxies.findAll(t);
    requireUniqueName(all, e, "apiProxy");
    if (e.status != ApiStatus.retired)
      foreach (o; all)
        if (o.id != e.id && o.status != ApiStatus.retired && o.basePath == e.basePath)
          throw IsuException.conflict("rule.basePathExists", e.basePath, o.id.value);
    if (creating && e.status != ApiStatus.draft && e.status != ApiStatus.published)
      throw IsuException.ruleViolation("rule.apiTransition", cast(string) ApiStatus.draft, cast(string) e.status);
    if (!creating && !isAllowedApiTransition(previous, e.status))
      throw IsuException.ruleViolation("rule.apiTransition", cast(string) previous, cast(string) e.status);
    if (creating) {
      auto limit = tenantQuotaOf(t).apiProxies;
      if (TenantQuota.exceeded(limit, repos.apiProxies.countAll(t)))
        throw IsuException.ruleViolation("rule.quotaApiProxies", t.value, limit.to!string);
    }
    if (e.status == ApiStatus.published && e.publishedAt == 0)
      e.publishedAt = now;
    if (e.status != previous || creating) {
      auto data = Json(["apiProxy": Json(e.id.value), "basePath": Json(e.basePath), "status": Json(cast(string) e.status)]);
      if (e.status == ApiStatus.published)
        webhooks.dispatch(t, "api.published", data);
      else if (e.status == ApiStatus.retired)
        webhooks.dispatch(t, "api.retired", data);
    }
  }

  protected override Json beforeRemove(TenantId t, const ApiProxy e, const Caller caller) {
    if (e.isLive)
      throw IsuException.ruleViolation("rule.apiLive", e.id.value);
    foreach (p; repos.apiProducts.findAll(t))
      if (p.apiProxyIds.canFind(e.id.value))
        throw IsuException.ruleViolation("rule.apiInProduct", e.id.value, p.id.value);
    return Json.emptyObject;
  }
}

class ManageApiProductsUseCase : ResourceInteractor!(ApiProduct, ApiProductId, ApiProductInput), IManageApiProducts {
  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  mixin ReadScoped!(ApiProduct, ApiProductId);

  private ApiStatus previous = ApiStatus.draft;

  protected override IIsuRepository!(ApiProduct, ApiProductId) store() {
    return repos.apiProducts;
  }

  protected override string term() {
    return "apiProduct";
  }

  protected override string eventPrefix() {
    return "product";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override ApiProductInput toInput(const ApiProduct e) {
    return ApiProductInput(e.name, e.title, e.description, e.apiProxyIds.dup, e.environments.dup, e.oauthScopes.dup,
      e.quotaPerMinute, e.isPublic, cast(string) e.status);
  }

  protected override void fromInput(TenantId t, ref ApiProduct e, ApiProductInput i, bool creating, const Caller caller) {
    previous = creating ? ApiStatus.draft : e.status;
    e.name = i.name.strip;
    e.title = i.title.strip;
    e.description = i.description.strip;
    e.apiProxyIds = cleanList(i.apiProxyIds);
    foreach (p; e.apiProxyIds)
      required(repos.apiProxies.findById(t, ApiProxyId(p)), "apiProxy", p);
    e.environments = cleanList(i.environments);
    e.oauthScopes = cleanList(i.oauthScopes);
    e.quotaPerMinute = i.quotaPerMinute;
    e.isPublic = i.isPublic;
    e.status = parseDomainEnumOr!ApiStatus(i.status, ApiStatus.draft, "status");
  }

  protected override void beforeSave(TenantId t, ref ApiProduct e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.apiProducts.findAll(t), e, "apiProduct");
    if (!creating && !isAllowedApiTransition(previous, e.status))
      throw IsuException.ruleViolation("rule.apiTransition", cast(string) previous, cast(string) e.status);
    if (e.status == ApiStatus.published)
      foreach (p; e.apiProxyIds)
        if (!repos.apiProxies.findById(t, ApiProxyId(p)).isLive)
          throw IsuException.ruleViolation("rule.productProxyNotLive", e.id.value, p);
  }
}

// ── event mesh ───────────────────────────────────────────────────────────

class ManageQueuesUseCase : ResourceInteractor!(MessageQueue, MessageQueueId, QueueInput), IManageQueues {
  protected WebhookDispatcher webhooks;

  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy,
    WebhookDispatcher webhooks) {
    super(repos, clock, audit, unitOfWork, policy);
    this.webhooks = webhooks;
  }

  mixin ReadScoped!(MessageQueue, MessageQueueId);

  protected override IIsuRepository!(MessageQueue, MessageQueueId) store() {
    return repos.queues;
  }

  protected override string term() {
    return "queue";
  }

  protected override string eventPrefix() {
    return "queue";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override QueueInput toInput(const MessageQueue e) {
    return QueueInput(e.name, e.description, cast(string) e.status, e.maxMessages, e.maxMessageSizeKb,
      e.retentionHours, e.deadMessageQueueId);
  }

  protected override void fromInput(TenantId t, ref MessageQueue e, QueueInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.status = parseDomainEnumOr!QueueStatus(i.status, QueueStatus.active, "status");
    e.maxMessages = i.maxMessages;
    e.maxMessageSizeKb = i.maxMessageSizeKb;
    e.retentionHours = i.retentionHours;
    e.deadMessageQueueId = i.deadMessageQueueId.strip;
    if (e.deadMessageQueueId.length && e.deadMessageQueueId != e.id.value)
      queueOf(t, e.deadMessageQueueId);
  }

  protected override void beforeSave(TenantId t, ref MessageQueue e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.queues.findAll(t), e, "queue");
  }

  protected override Json beforeRemove(TenantId t, const MessageQueue e, const Caller caller) {
    foreach (q; repos.queues.findAll(t))
      if (q.id != e.id && q.deadMessageQueueId == e.id.value)
        throw IsuException.ruleViolation("rule.queueIsDeadMessageQueue", e.id.value, q.id.value);
    return Json(["subscriptions": Json(repos.subscriptions.removeByReference(t, "queueId", e.id.value)),
      "messages": Json(e.messageCount)]);
  }

  MessageQueue purge(TenantId t, MessageQueueId id, const Caller caller) {
    caller.require(operateScope);
    auto q = get(t, id, caller);
    auto purged = q.messageCount;
    q.discardedTotal += purged;
    q.messageCount = 0;
    stampUpdated(q, caller.user, now);
    repos.queues.save(q);
    emit("queue.purged", t, caller.user, q.id.value, Json(["messages": Json(purged)]));
    return q;
  }

  PublishResult publish(PublishEventCommand c) {
    c.caller.require(operateScope);
    auto t = c.tenantId;
    auto topic = c.topic.strip;
    if (!isValidTopic(topic))
      throw IsuException.invalid("error.invalidTopic", c.topic);
    requireMaxLength(c.payload, maxPayloadLength, "payload");
    PublishResult r;
    r.topic = topic;
    auto at = now;
    auto sizeKb = cast(long)(c.payload.length + 1023) / 1024;
    MessageQueue[string] queues;
    foreach (q; repos.queues.findAll(t))
      queues[q.id.value] = q;
    bool[string] changed, reportedFull;
    string[] queueIds;

    // put one event into a queue (or its dead message queue)
    void enqueue(string queueId, bool deadLetter) {
      auto q = queueId in queues;
      if (q is null || q.status != QueueStatus.active || sizeKb > q.maxMessageSizeKb) {
        r.discarded++;
        return;
      }
      if (q.isFull) {
        if (q.id.value !in reportedFull) {
          reportedFull[q.id.value] = true;
          auto data = Json(["queue": Json(q.id.value), "maxMessages": Json(q.maxMessages)]);
          emit("queue.full", t, c.caller.user, q.id.value, data);
          webhooks.dispatch(t, "queue.full", data);
        }
        if (!deadLetter && q.deadMessageQueueId.length && q.deadMessageQueueId != q.id.value) {
          auto before = r.enqueued;
          enqueue(q.deadMessageQueueId, true);
          if (r.enqueued > before) {
            r.enqueued--;
            r.deadLettered++;
          }
        } else
          r.discarded++;
        return;
      }
      q.messageCount++;
      q.enqueuedTotal++;
      q.lastEnqueuedAt = at;
      changed[q.id.value] = true;
      r.enqueued++;
      if (!queueIds.canFind(q.id.value))
        queueIds ~= q.id.value;
    }

    batch(() {
      foreach (s; repos.subscriptions.findAll(t))
        if (s.matches(topic)) {
          r.subscriptions++;
          s.matchedTotal++;
          s.lastMatchedAt = at;
          repos.subscriptions.save(s);
          enqueue(s.queueId, false);
        }
      foreach (id; changed.keys)
        repos.queues.save(queues[id]);
    });
    r.queues = queueIds.join(",");
    emit("event.published", t, c.caller.user, topic, resultJson(r));
    return r;
  }
}

class ManageSubscriptionsUseCase : ResourceInteractor!(TopicSubscription, TopicSubscriptionId, SubscriptionInput),
IManageSubscriptions {
  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  mixin ReadScoped!(TopicSubscription, TopicSubscriptionId);

  protected override IIsuRepository!(TopicSubscription, TopicSubscriptionId) store() {
    return repos.subscriptions;
  }

  protected override string term() {
    return "subscription";
  }

  protected override string eventPrefix() {
    return "topic";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override SubscriptionInput toInput(const TopicSubscription e) {
    return SubscriptionInput(e.queueId, e.name, e.topicPattern, cast(string) e.status);
  }

  protected override void fromInput(TenantId t, ref TopicSubscription e, SubscriptionInput i, bool creating,
    const Caller caller) {
    e.queueId = queueOf(t, i.queueId).id.value;
    e.name = i.name.strip;
    e.topicPattern = i.topicPattern.strip;
    e.status = parseDomainEnumOr!SubscriptionStatus(i.status, SubscriptionStatus.active, "status");
  }

  protected override void beforeSave(TenantId t, ref TopicSubscription e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.subscriptions.findAll(t), e, "subscription");
  }
}

// ── B2B ──────────────────────────────────────────────────────────────────

class ManagePartnersUseCase : ResourceInteractor!(TradingPartner, TradingPartnerId, PartnerInput), IManagePartners {
  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  mixin ReadScoped!(TradingPartner, TradingPartnerId);

  protected override IIsuRepository!(TradingPartner, TradingPartnerId) store() {
    return repos.partners;
  }

  protected override string term() {
    return "partner";
  }

  protected override string eventPrefix() {
    return "partner";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override PartnerInput toInput(const TradingPartner e) {
    return PartnerInput(e.name, e.description, cast(string) e.partnerType, cast(string) e.standard, e.identifier,
      e.identifierScheme, e.country, e.contactName, e.contactEmail, e.agreements.dup, e.active);
  }

  protected override void fromInput(TenantId t, ref TradingPartner e, PartnerInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.partnerType = parseDomainEnumOr!PartnerType(i.partnerType, PartnerType.customer, "partnerType");
    e.standard = parseDomainEnumOr!B2bStandard(i.standard, B2bStandard.edifact, "standard");
    e.identifier = i.identifier.strip;
    e.identifierScheme = i.identifierScheme.strip;
    e.country = i.country.strip.toUpper;
    e.contactName = i.contactName.strip;
    e.contactEmail = i.contactEmail.strip;
    e.agreements = cleanList(i.agreements);
    e.active = i.active;
  }

  protected override void beforeSave(TenantId t, ref TradingPartner e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.partners.findAll(t), e, "partner");
  }
}

// ── message monitor ──────────────────────────────────────────────────────

class MonitorMessagesUseCase : IsuInteractor, IMonitorMessages {
  protected ManageFlowsUseCase flows;

  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy,
    ManageFlowsUseCase flows) {
    super(repos, clock, audit, unitOfWork, policy);
    this.flows = flows;
  }

  MessageLog get(TenantId t, MessageLogId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.messages.findById(t, id), "message", id.value);
  }

  MessageLog[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    auto all = repos.messages.findAll(t);
    all.reverse();
    return all;
  }

  private MessageLog failed(TenantId t, MessageLogId id, const Caller caller) {
    caller.require(operateScope);
    auto m = get(t, id, caller);
    if (m.status != MessageStatus.failed)
      throw IsuException.ruleViolation("rule.messageNotFailed", m.id.value, "@status." ~ cast(string) m.status);
    return m;
  }

  MessageLog retry(TenantId t, MessageLogId id, const Caller caller) {
    auto m = failed(t, id, caller);
    SendMessageCommand c;
    c.tenantId = t;
    c.caller = caller.copy;
    c.flowId = m.flowId;
    c.payload = m.payload;
    c.sender = m.sender;
    c.correlationId = m.correlationId;
    c.channel = "retry";
    return flows.process(c, m);
  }

  MessageLog cancel(TenantId t, MessageLogId id, const Caller caller) {
    auto m = failed(t, id, caller);
    m.status = MessageStatus.cancelled;
    m.payload = "";
    stampUpdated(m, caller.user, now);
    repos.messages.save(m);
    emit("message.cancelled", t, caller.user, m.id.value, Json(["flow": Json(m.flowId)]));
    return m;
  }

  void remove(TenantId t, MessageLogId id, const Caller caller) {
    caller.require(configureScope);
    auto m = get(t, id, caller);
    repos.messages.removeById(t, m.id);
    emit("message.deleted", t, caller.user, m.id.value);
  }
}

// ── integration of other systems ─────────────────────────────────────────

/// Delivers events to the subscribed webhooks (simulated without
/// allowOutboundHttp). Failures never fail the operation that caused the
/// event; they are counted on the webhook.
class WebhookDispatcher : IsuInteractor {
  protected IHttpGateway http;

  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy,
    IHttpGateway http) {
    super(repos, clock, audit, unitOfWork, policy);
    this.http = http;
  }

  /// Send the event to every subscribed webhook; returns the number of deliveries.
  size_t dispatch(TenantId t, string event, Json data) {
    size_t n;
    foreach (w; repos.webhooks.findAll(t))
      if (w.subscribes(event)) {
        deliver(t, w, event, data);
        n++;
      }
    return n;
  }

  /// Send one event to one webhook and record the result.
  Webhook deliver(TenantId t, Webhook w, string event, Json data) @trusted {
    auto payload = Json([
      "event": Json(event), "tenant": Json(t.value), "webhook": Json(w.id.value),
      "occurredAt": Json(isoTimeText(now)), "data": data
    ]);
    auto reply = http.send(HttpCall("POST", w.url, payload.toString, [
        "Content-Type": "application/json", "X-Isu-Event": event
      ]));
    w.recordDelivery(now, reply.status, reply.error);
    repos.webhooks.save(w);
    if (w.consecutiveFailures == failingAfter)
      emit("webhook.failing", t, UserId(systemActor), w.id.value, Json(["status": Json(reply.status)]));
    return w;
  }
}

class ManageWebhooksUseCase : ResourceInteractor!(Webhook, WebhookId, WebhookInput), IManageWebhooks {
  protected WebhookDispatcher dispatcher;

  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy,
    WebhookDispatcher dispatcher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.dispatcher = dispatcher;
  }

  protected override IIsuRepository!(Webhook, WebhookId) store() {
    return repos.webhooks;
  }

  protected override string term() {
    return "webhook";
  }

  protected override string eventPrefix() {
    return "webhook";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override WebhookInput toInput(const Webhook e) {
    return WebhookInput(e.name, e.description, e.url, e.events.dup, e.active);
  }

  protected override void fromInput(TenantId t, ref Webhook e, WebhookInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.url = i.url.strip;
    e.events = cleanList(i.events);
    e.active = i.active;
  }

  protected override void beforeSave(TenantId t, ref Webhook e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.webhooks.findAll(t), e, "webhook");
    if (changed.canFind("url"))
      e.consecutiveFailures = 0;
  }

  override Webhook get(TenantId t, WebhookId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Webhook[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  Webhook test(TenantId t, WebhookId id, const Caller caller) {
    caller.require(configureScope);
    auto w = get(t, id, caller);
    w = dispatcher.deliver(t, w, "webhook.test", Json(["message": Json("Test event of the integration suite")]));
    emit("webhook.tested", t, caller.user, w.id.value, Json(["status": Json(w.lastStatus)]));
    return w;
  }
}

class ManageAccountsUseCase : ResourceInteractor!(ServiceAccount, ServiceAccountId, AccountInput), IManageAccounts {
  protected IPasswordHasher hasher;
  protected ITokenIssuer issuer;
  protected ISecretGenerator secrets;

  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy,
    IPasswordHasher hasher, ITokenIssuer issuer, ISecretGenerator secrets) {
    super(repos, clock, audit, unitOfWork, policy);
    this.hasher = hasher;
    this.issuer = issuer;
    this.secrets = secrets;
  }

  protected override IIsuRepository!(ServiceAccount, ServiceAccountId) store() {
    return repos.accounts;
  }

  protected override string term() {
    return "account";
  }

  protected override string eventPrefix() {
    return "account";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override AccountInput toInput(const ServiceAccount e) {
    return AccountInput(e.name, e.description, e.scopes.dup, cast(string) e.status, validityText(e.expiresAt, true));
  }

  protected override void fromInput(TenantId t, ref ServiceAccount e, AccountInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    auto scopes = normalizeScopes(i.scopes);
    if (scopes.canFind(adminScope))
      throw IsuException.invalid("error.invalidValue", "@field.scopes", adminScope, accountScopes.join(", "));
    e.scopes = scopes;
    e.status = parseDomainEnumOr!AccountStatus(i.status, AccountStatus.active, "status");
    e.expiresAt = validityTime(i.expiresAt, "expiresAt", true);
  }

  protected override void beforeSave(TenantId t, ref ServiceAccount e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.accounts.findAll(t), e, "account");
  }

  override ServiceAccount get(TenantId t, ServiceAccountId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override ServiceAccount[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  string rotateSecret(TenantId t, ServiceAccountId id, const Caller caller) {
    caller.require(configureScope);
    auto a = get(t, id, caller);
    auto secret = secrets.generate();
    a.secretHash = hasher.hash(secret);
    a.secretHint = secret[$ - 4 .. $];
    a.secretCreatedAt = now;
    stampUpdated(a, caller.user, now);
    repos.accounts.save(a);
    emit("secret.generated", t, caller.user, a.id.value);
    return secret;
  }

  IssuedToken authenticate(TenantId t, string clientId, string clientSecret) {
    auto id = clientId.strip;
    if (id.length == 0 || clientSecret.length == 0)
      throw IsuException.unauthorized("auth.missingCredentials");
    ServiceAccount a;
    if (isValidId(id))
      a = repos.accounts.findById(t, ServiceAccountId(id));
    if (a.isNull || a.secretHash.length == 0 || !hasher.verify(clientSecret, a.secretHash)) {
      emit("token.failed", t, UserId(id), id);
      throw IsuException.unauthorized("auth.invalidCredentials");
    }
    if (!a.isUsableAt(now)) {
      emit("token.refused", t, UserId(id), id, Json(["status": Json(cast(string) a.status)]));
      throw IsuException.unauthorized("auth.accountInactive", id);
    }
    a.lastUsedAt = now;
    repos.accounts.save(a);
    UserAccount principal;
    principal.id = UserAccountId(id);
    principal.tenantId = t;
    principal.displayName = a.name;
    emit("token.issued", t, UserId(id), id);
    return issuer.issue(t, principal, a.scopes);
  }
}
