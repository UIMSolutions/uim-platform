/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The automation content (write: Design; built-in content: Configure):
///
///   catalogs     unique names; built-in catalogs cannot be changed; a
///                catalog with commands cannot be deleted; export / import
///                as a content document
///   commands     unique names; the definition (parameters, steps, outputs)
///                is validated, called commands must exist; built-in
///                commands cannot be changed (copy them); commands used by
///                input sets, schedules, triggers or other commands cannot
///                be deleted; the plan of the tenant limits their number
///   input sets   stored inputs of a command; sensitive values are masked
///   schedules    once or cron; next run computed; pause / resume (Execute)
///   triggers     run a command when matching events are published
///   accounts     service accounts with hashed secrets (Configure)
module uim.platform.automation_pilot.application.usecases.automation;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// Format marker of the content documents (export / import).
enum string contentFormat = "uim.automationpilot.catalog/1";

class ManageCatalogsUseCase : ResourceInteractor!(Catalog, CatalogId, CatalogInput), IManageCatalogs {
  protected ManageCommandsUseCase commands;

  this(AplRepositories repos, IClock clock, IAuditTrail audit, IAplUnitOfWork unitOfWork, AplPolicy policy,
    ManageCommandsUseCase commands) {
    super(repos, clock, audit, unitOfWork, policy);
    this.commands = commands;
  }

  protected override IAplRepository!(Catalog, CatalogId) store() {
    return repos.catalogs;
  }

  protected override string term() {
    return "catalog";
  }

  protected override string eventPrefix() {
    return "catalog";
  }

  protected override string writeScope() {
    return designScope;
  }

  protected override CatalogInput toInput(const Catalog e) {
    return CatalogInput(e.name, e.description, e.version_, e.labels.dup);
  }

  protected override void fromInput(TenantId t, ref Catalog e, CatalogInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.version_ = i.version_.strip.length ? i.version_.strip : "1.0.0";
    e.labels = cleanList(i.labels);
  }

  protected override void authorizeWrite(TenantId t, const Catalog e, const Caller caller) {
    caller.require(designScope);
    if (e.builtIn && !loading)
      throw AplException.ruleViolation("rule.builtInCatalog", e.id.value);
  }

  protected override void beforeSave(TenantId t, ref Catalog e, bool creating, const string[] changed, const Caller caller) {
    requireUniqueName(repos.catalogs.findAll(t), e, "catalog");
  }

  protected override Json beforeRemove(TenantId t, const Catalog e, const Caller caller) {
    auto n = repos.commands.countByReference(t, "catalogId", e.id.value);
    if (n > 0)
      throw AplException.ruleViolation("rule.catalogInUse", e.id.value, n.to!string);
    return Json.emptyObject;
  }

  override Catalog get(TenantId t, CatalogId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Catalog[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  private bool loading; /// built-in content is being written

  size_t loadBuiltIn(TenantId t, const Caller caller) {
    caller.require(configureScope);
    size_t added;
    loading = true;
    commands.loading = true;
    scope (exit) {
      loading = false;
      commands.loading = false;
    }
    batch(() {
      foreach (entry; builtInCatalogs) {
        if (!repos.catalogs.existsById(t, CatalogId(entry.id))) {
          auto c = create(createCommand(t, caller.copy, entry.id, entry.input));
          c.builtIn = true;
          repos.catalogs.save(c);
        }
        foreach (cmd; entry.commands) {
          if (repos.commands.existsById(t, CommandId(cmd.id)))
            continue;
          auto input = cmd.input;
          input.catalogId = entry.id;
          auto x = commands.create(createCommand(t, caller.copy, cmd.id, input));
          x.builtIn = true;
          repos.commands.save(x);
          added++;
        }
      }
    });
    return added;
  }

  Json exportCatalog(TenantId t, CatalogId id, const Caller caller) @trusted {
    caller.require(designScope);
    auto c = get(t, id, caller);
    auto doc = Json.emptyObject;
    doc["format"] = contentFormat;
    doc["catalog"] = Json([
      "id": Json(c.id.value), "name": Json(c.name), "description": Json(c.description),
      "version": Json(c.version_), "labels": textsJson(c.labels)
    ]);
    auto cmds = Json.emptyArray;
    foreach (x; repos.commands.findByReference(t, "catalogId", c.id.value)) {
      auto o = Json.emptyObject;
      o["id"] = x.id.value;
      o["name"] = x.name;
      o["description"] = x.description;
      o["version"] = x.version_;
      o["parameters"] = parseJsonString(x.parameters);
      o["steps"] = parseJsonString(x.steps);
      o["outputs"] = parseJsonString(x.outputs);
      o["timeoutSeconds"] = x.timeoutSeconds;
      o["labels"] = textsJson(x.labels);
      o["deprecated"] = x.deprecated_;
      cmds ~= o;
    }
    doc["commands"] = cmds;
    emit("catalog.exported", t, caller.user, c.id.value);
    return doc;
  }

  Catalog importCatalog(TenantId t, Json content, const Caller caller) @trusted {
    caller.require(designScope);
    if (content.type != Json.Type.object || jsonText(content, "format") != contentFormat || "catalog" !in content
      || content["catalog"].type != Json.Type.object)
      throw AplException.invalid("error.contentFormat", contentFormat);
    auto c = content["catalog"];
    auto id = jsonText(c, "id").strip;
    requireId(id, "catalogId");
    auto existing = repos.catalogs.findById(t, CatalogId(id));
    if (!existing.isNull && existing.builtIn)
      throw AplException.ruleViolation("rule.builtInCatalog", id);
    auto input = CatalogInput(jsonText(c, "name"), jsonText(c, "description"), jsonText(c, "version"), jsonTexts(c, "labels"));
    Json[] items;
    if ("commands" in content && content["commands"].type == Json.Type.array)
      items = content["commands"].get!(Json[]);
    if (items.length > 500)
      throw AplException.invalid("error.tooManyValues", "@field.commands", "500");
    Catalog result;
    batch(() {
      if (existing.isNull)
        result = create(createCommand(t, caller.copy, id, input));
      else
        result = update(updateCommand(t, caller.copy, id, input, "name", "description", "version_", "labels"));
      foreach (o; items) {
        if (o.type != Json.Type.object)
          throw AplException.invalid("error.contentFormat", contentFormat);
        auto cid = jsonText(o, "id").strip;
        requireId(cid, "commandId");
        CommandInput ci;
        ci.catalogId = id;
        ci.name = jsonText(o, "name");
        ci.description = jsonText(o, "description");
        ci.version_ = jsonText(o, "version");
        ci.parameters = jsonPart(o, "parameters");
        ci.steps = jsonPart(o, "steps");
        ci.outputs = jsonPart(o, "outputs");
        ci.timeoutSeconds = "timeoutSeconds" in o && o["timeoutSeconds"].type == Json.Type.int_
          ? o["timeoutSeconds"].get!long : 600;
        ci.labels = jsonTexts(o, "labels");
        ci.deprecated_ = "deprecated" in o && o["deprecated"].type == Json.Type.bool_ && o["deprecated"].get!bool;
        auto old = repos.commands.findById(t, CommandId(cid));
        if (old.isNull)
          commands.create(createCommand(t, caller.copy, cid, ci));
        else {
          if (old.catalogId != id)
            throw AplException.conflict("rule.commandOtherCatalog", cid, old.catalogId);
          commands.update(updateCommand(t, caller.copy, cid, ci, "name", "description", "version_", "parameters",
            "steps", "outputs", "timeoutSeconds", "labels", "deprecated_"));
        }
      }
    });
    emit("catalog.imported", t, caller.user, id, Json(["commands": Json(items.length)]));
    return result;
  }
}

private Json textsJson(const string[] values) {
  auto a = Json.emptyArray;
  foreach (v; values)
    a ~= Json(v);
  return a;
}

private string jsonText(Json o, string key) @trusted {
  return key in o && o[key].type == Json.Type.string ? o[key].get!string : "";
}

private string[] jsonTexts(Json o, string key) @trusted {
  string[] values;
  if (key in o && o[key].type == Json.Type.array)
    foreach (v; o[key].get!(Json[]))
      if (v.type == Json.Type.string)
        values ~= v.get!string;
  return values;
}

/// A definition part: an array, or its JSON text.
private string jsonPart(Json o, string key) @trusted {
  if (key !in o)
    return "[]";
  return o[key].type == Json.Type.string ? o[key].get!string : o[key].toString;
}

class ManageCommandsUseCase : ResourceInteractor!(Command, CommandId, CommandInput), IManageCommands {
  this(AplRepositories repos, IClock clock, IAuditTrail audit, IAplUnitOfWork unitOfWork, AplPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  package bool loading; /// built-in content is being written

  protected override IAplRepository!(Command, CommandId) store() {
    return repos.commands;
  }

  protected override string term() {
    return "command";
  }

  protected override string eventPrefix() {
    return "command";
  }

  protected override string writeScope() {
    return designScope;
  }

  protected override CommandInput toInput(const Command e) {
    return CommandInput(e.catalogId, e.name, e.description, e.version_, e.parameters, e.steps, e.outputs,
      e.timeoutSeconds, e.labels.dup, e.deprecated_);
  }

  protected override void fromInput(TenantId t, ref Command e, CommandInput i, bool creating, const Caller caller) {
    auto catalog = catalogOf(t, i.catalogId);
    if (catalog.builtIn && !loading)
      throw AplException.ruleViolation("rule.builtInCatalog", catalog.id.value);
    e.catalogId = catalog.id.value;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.version_ = i.version_.strip.length ? i.version_.strip : "1.0.0";
    e.parameters = i.parameters.strip.length ? i.parameters : "[]";
    e.steps = i.steps.strip.length ? i.steps : "[]";
    e.outputs = i.outputs.strip.length ? i.outputs : "[]";
    e.timeoutSeconds = i.timeoutSeconds > 0 ? i.timeoutSeconds : 600;
    e.labels = cleanList(i.labels);
    e.deprecated_ = i.deprecated_;
    e.normalize();
  }

  protected override void authorizeWrite(TenantId t, const Command e, const Caller caller) {
    caller.require(designScope);
    if (e.builtIn && !loading)
      throw AplException.ruleViolation("rule.builtInCommand", e.id.value);
  }

  protected override void beforeSave(TenantId t, ref Command e, bool creating, const string[] changed, const Caller caller) {
    requireUniqueName(repos.commands.findAll(t), e, "command");
    foreach (called; e.definition.calledCommands)
      if (called != e.id.value)
        commandOf(t, called);
    if (creating && !loading) {
      auto limit = tenantQuotaOf(t).commands;
      if (TenantQuota.exceeded(limit, repos.commands.findAll(t).count!(c => !c.builtIn)))
        throw AplException.ruleViolation("rule.quotaCommands", t.value, limit.to!string);
    }
  }

  protected override Json beforeRemove(TenantId t, const Command e, const Caller caller) {
    auto id = e.id.value;
    auto users = repos.inputSets.countByReference(t, "commandId", id) + repos.schedules.countByReference(t,
      "commandId", id) + repos.triggers.countByReference(t, "commandId", id);
    if (users > 0)
      throw AplException.ruleViolation("rule.commandInUse", id, users.to!string);
    foreach (other; repos.commands.findAll(t))
      if (other.id.value != id && other.definition.calledCommands.canFind(id))
        throw AplException.ruleViolation("rule.commandCalled", id, other.id.value);
    return Json.emptyObject;
  }

  override Command get(TenantId t, CommandId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Command[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  Command copy(TenantId t, CommandId id, string newId, string catalogId, const Caller caller) {
    caller.require(designScope);
    auto source = get(t, id, caller);
    auto input = toInput(source);
    auto catalog = catalogId.strip.length ? catalogId.strip : source.catalogId;
    if (catalogOf(t, catalog).builtIn) {
      auto custom = repos.catalogs.findAll(t).filter!(c => !c.builtIn);
      if (catalogId.strip.length || custom.empty)
        throw AplException.ruleViolation("rule.builtInCatalog", catalog);
      catalog = custom.front.id.value;
    }
    input.catalogId = catalog;
    // a free name: "<name> (copy)", "<name> (copy 2)", …
    import std.uni : icmp;

    auto names = repos.commands.findAll(t).map!(c => c.name).array;
    auto name = source.name ~ " (copy)";
    for (int n = 2; names.any!(x => icmp(x, name) == 0); n++)
      name = source.name ~ " (copy " ~ n.to!string ~ ")";
    input.name = name;
    input.deprecated_ = false;
    auto c = create(createCommand(t, caller.copy, newId, input));
    emit("command.copied", t, caller.user, c.id.value, Json(["source": Json(source.id.value)]));
    return c;
  }
}

class ManageInputSetsUseCase : ResourceInteractor!(InputSet, InputSetId, InputSetInput), IManageInputSets {
  this(AplRepositories repos, IClock clock, IAuditTrail audit, IAplUnitOfWork unitOfWork, AplPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IAplRepository!(InputSet, InputSetId) store() {
    return repos.inputSets;
  }

  protected override string term() {
    return "inputSet";
  }

  protected override string eventPrefix() {
    return "inputset";
  }

  protected override string writeScope() {
    return designScope;
  }

  protected override string[] immutableAttributes() {
    return ["commandId"];
  }

  /// The stored values masked (an unchanged update sends the masks back).
  protected override InputSetInput toInput(const InputSet e) {
    return InputSetInput(e.name, e.description, e.commandId, e.maskedValues, e.sensitiveKeys.dup);
  }

  protected override void fromInput(TenantId t, ref InputSet e, InputSetInput i, bool creating, const Caller caller) {
    auto command = commandOf(t, i.commandId);
    auto d = command.definition;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.commandId = command.id.value;
    // secret parameters are always sensitive
    e.sensitiveKeys = cleanList(i.sensitiveKeys ~ d.secretKeys);
    e.assignValues(i.values);
    foreach (k, v; e.valueMap) {
      auto p = d.parameter(k);
      if (p.key.length == 0)
        throw AplException.invalid("error.unknownInput", k);
      checkValue(p, v);
    }
  }

  protected override void beforeSave(TenantId t, ref InputSet e, bool creating, const string[] changed, const Caller caller) {
    requireUniqueName(repos.inputSets.findAll(t), e, "inputSet");
  }

  protected override Json beforeRemove(TenantId t, const InputSet e, const Caller caller) {
    auto users = repos.schedules.countByReference(t, "inputSetId", e.id.value) + repos.triggers.countByReference(t,
      "inputSetId", e.id.value);
    if (users > 0)
      throw AplException.ruleViolation("rule.inputSetInUse", e.id.value, users.to!string);
    return Json.emptyObject;
  }

  override InputSet get(TenantId t, InputSetId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override InputSet[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

class ManageSchedulesUseCase : ResourceInteractor!(Schedule, ScheduleId, ScheduleInput), IManageSchedules {
  this(AplRepositories repos, IClock clock, IAuditTrail audit, IAplUnitOfWork unitOfWork, AplPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IAplRepository!(Schedule, ScheduleId) store() {
    return repos.schedules;
  }

  protected override string term() {
    return "schedule";
  }

  protected override string eventPrefix() {
    return "schedule";
  }

  protected override string writeScope() {
    return designScope;
  }

  protected override ScheduleInput toInput(const Schedule e) {
    return ScheduleInput(e.name, e.description, e.commandId, e.inputSetId, e.input.dup, cast(string) e.kind, e.cron,
      e.runAt > 0 ? isoTimeText(e.runAt) : "");
  }

  protected override void fromInput(TenantId t, ref Schedule e, ScheduleInput i, bool creating, const Caller caller) {
    auto command = commandOf(t, i.commandId);
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.commandId = command.id.value;
    e.inputSetId = inputSetFor(t, i.inputSetId, e.commandId);
    e.input = keyValueLines(parseKeyValues(i.input, "input"));
    foreach (k; e.input.map!(l => l[0 .. l.indexOf('=')]))
      if (command.definition.parameter(k).key.length == 0)
        throw AplException.invalid("error.unknownInput", k);
    e.kind = parseDomainEnumOr!ScheduleKind(i.kind, ScheduleKind.recurring, "kind");
    e.cron = e.kind == ScheduleKind.recurring ? parseCron(i.cron).text : i.cron.strip;
    e.runAt = parseIsoTime(i.runAt, "runAt");
  }

  protected override void beforeSave(TenantId t, ref Schedule e, bool creating, const string[] changed, const Caller caller) {
    requireUniqueName(repos.schedules.findAll(t), e, "schedule");
    if (creating) {
      auto limit = tenantQuotaOf(t).schedules;
      if (TenantQuota.exceeded(limit, repos.schedules.countAll(t)))
        throw AplException.ruleViolation("rule.quotaSchedules", t.value, limit.to!string);
    }
    if (creating || changed.canFind("kind") || changed.canFind("cron") || changed.canFind("runAt")) {
      if (e.kind == ScheduleKind.once && changed.canFind("runAt"))
        e.runs = 0;
      e.nextRunAt = e.nextAfter(now);
      if (e.status == ScheduleStatus.completed && e.nextRunAt > 0)
        e.status = ScheduleStatus.active;
    }
  }

  override Schedule get(TenantId t, ScheduleId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Schedule[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  Schedule pause(TenantId t, ScheduleId id, const Caller caller) {
    caller.require(executeScope);
    auto s = get(t, id, caller);
    if (!s.isActive)
      throw AplException.ruleViolation("rule.scheduleState", s.id.value, cast(string) s.status);
    s.status = ScheduleStatus.paused;
    stampUpdated(s, caller.user, now);
    repos.schedules.save(s);
    emit("schedule.paused", t, caller.user, s.id.value);
    return s;
  }

  Schedule resume(TenantId t, ScheduleId id, const Caller caller) {
    caller.require(executeScope);
    auto s = get(t, id, caller);
    if (s.status != ScheduleStatus.paused)
      throw AplException.ruleViolation("rule.scheduleState", s.id.value, cast(string) s.status);
    s.nextRunAt = s.nextAfter(now);
    s.status = s.nextRunAt > 0 ? ScheduleStatus.active : ScheduleStatus.completed;
    stampUpdated(s, caller.user, now);
    repos.schedules.save(s);
    emit("schedule.resumed", t, caller.user, s.id.value);
    return s;
  }

  /// After a run of the worker: counts, the next run, once schedules complete.
  void recordRun(TenantId t, ref Schedule s, const Execution e, UserId actor) {
    s.runs++;
    s.lastRunAt = now;
    s.lastExecutionId = e.id.value;
    s.lastStatus = cast(string) e.status;
    s.nextRunAt = s.nextAfter(now);
    if (s.nextRunAt == 0)
      s.status = ScheduleStatus.completed;
    stampUpdated(s, actor, now);
    repos.schedules.save(s);
  }

  /// A failed start (e.g. a deleted input set or the daily quota): the
  /// schedule moves on to its next run.
  void recordFailure(TenantId t, ref Schedule s, string message, UserId actor) {
    s.lastRunAt = now;
    s.lastStatus = "failed";
    s.lastExecutionId = "";
    s.nextRunAt = s.nextAfter(now);
    if (s.nextRunAt == 0)
      s.status = ScheduleStatus.completed;
    stampUpdated(s, actor, now);
    repos.schedules.save(s);
    emit("schedule.failed", t, actor, s.id.value, Json(["message": Json(message)]));
  }
}

class ManageTriggersUseCase : ResourceInteractor!(Trigger, TriggerId, TriggerInput), IManageTriggers {
  this(AplRepositories repos, IClock clock, IAuditTrail audit, IAplUnitOfWork unitOfWork, AplPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IAplRepository!(Trigger, TriggerId) store() {
    return repos.triggers;
  }

  protected override string term() {
    return "trigger";
  }

  protected override string eventPrefix() {
    return "trigger";
  }

  protected override string writeScope() {
    return designScope;
  }

  protected override TriggerInput toInput(const Trigger e) {
    return TriggerInput(e.name, e.description, e.eventType, e.source, e.condition, e.commandId, e.inputSetId,
      e.inputMapping.dup, e.active);
  }

  protected override void fromInput(TenantId t, ref Trigger e, TriggerInput i, bool creating, const Caller caller) {
    auto command = commandOf(t, i.commandId);
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.eventType = i.eventType.strip;
    e.source = i.source.strip;
    e.condition = i.condition.strip;
    e.commandId = command.id.value;
    e.inputSetId = inputSetFor(t, i.inputSetId, e.commandId);
    e.inputMapping = keyValueLines(parseKeyValues(i.inputMapping, "inputMapping"));
    foreach (l; e.inputMapping)
      if (command.definition.parameter(l[0 .. l.indexOf('=')]).key.length == 0)
        throw AplException.invalid("error.unknownInput", l[0 .. l.indexOf('=')]);
    e.active = i.active;
  }

  protected override void beforeSave(TenantId t, ref Trigger e, bool creating, const string[] changed, const Caller caller) {
    requireUniqueName(repos.triggers.findAll(t), e, "trigger");
  }

  override Trigger get(TenantId t, TriggerId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Trigger[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

class ManageAccountsUseCase : ResourceInteractor!(ServiceAccount, ServiceAccountId, AccountInput), IManageAccounts {
  protected IPasswordHasher hasher;
  protected ITokenIssuer issuer;
  protected ISecretGenerator secrets;

  this(AplRepositories repos, IClock clock, IAuditTrail audit, IAplUnitOfWork unitOfWork, AplPolicy policy,
    IPasswordHasher hasher, ITokenIssuer issuer, ISecretGenerator secrets) {
    super(repos, clock, audit, unitOfWork, policy);
    this.hasher = hasher;
    this.issuer = issuer;
    this.secrets = secrets;
  }

  protected override IAplRepository!(ServiceAccount, ServiceAccountId) store() {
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
      throw AplException.invalid("error.invalidValue", "@field.scopes", adminScope, accountScopes.join(", "));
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
      throw AplException.unauthorized("auth.missingCredentials");
    ServiceAccount a;
    if (isValidId(id))
      a = repos.accounts.findById(t, ServiceAccountId(id));
    if (a.isNull || a.secretHash.length == 0 || !hasher.verify(clientSecret, a.secretHash)) {
      emit("token.failed", t, UserId(id), id);
      throw AplException.unauthorized("auth.invalidCredentials");
    }
    if (!a.isUsableAt(now)) {
      emit("token.refused", t, UserId(id), id, Json(["status": Json(cast(string) a.status)]));
      throw AplException.unauthorized("auth.accountInactive", id);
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
