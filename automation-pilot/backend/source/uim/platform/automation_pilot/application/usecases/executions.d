/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Executions (read: Read; run, decide, cancel, retry, publish: Execute;
/// delete finished ones: Configure):
///
///   execute   input = input set values, overridden by the given values;
///             resolved against the command's parameters; the steps run
///             at once until the execution is finished or waits
///   decide    approve / reject the waiting approval step — four eyes:
///             not by the starter (unless a trusted local caller)
///   cancel    a waiting execution
///   retry     a failed, cancelled or timed out execution: a new one with
///             the same input (secrets come back from the input set)
///   publish   an event starts every matching trigger's command
///
/// The plan of the tenant limits the executions per day.
module uim.platform.automation_pilot.application.usecases.executions;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

class ManageExecutionsUseCase : AplInteractor, IManageExecutions {
  protected IHttpGateway http;

  this(AplRepositories repos, IClock clock, IAuditTrail audit, IAplUnitOfWork unitOfWork, AplPolicy policy,
    IHttpGateway http) {
    super(repos, clock, audit, unitOfWork, policy);
    this.http = http;
  }

  /// The environment of the engine: the gateway, the tenant's commands, the clock.
  protected StepEnvironment environment(TenantId t) {
    StepEnvironment env;
    env.http = (HttpCall c) => http.send(c);
    env.definitionOf = (string id) => commandOf(t, id).definition;
    env.now = () => now;
    return env;
  }

  Execution get(TenantId t, ExecutionId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.executions.findById(t, id), "execution", id.value);
  }

  Execution[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return repos.executions.findAll(t);
  }

  Execution execute(ExecuteCommand c) {
    c.caller.require(executeScope);
    auto t = c.tenantId;
    auto command = commandOf(t, c.commandId);
    auto d = command.definition;
    // quota of the plan
    auto limit = tenantQuotaOf(t).executionsPerDay;
    if (TenantQuota.exceeded(limit, repos.executions.countSince(t, plusDays(now, -1))))
      throw AplException.ruleViolation("rule.quotaExecutions", t.value, limit.to!string);
    // input: input set, then the given values
    string[string] given;
    auto setId = inputSetFor(t, c.inputSetId, command.id.value);
    if (setId.length)
      foreach (k, v; inputSetOf(t, setId).valueMap)
        given[k] = v;
    foreach (k, v; parseKeyValues(c.input, "input")) {
      if (v == maskedValue)
        continue; // a mask keeps the value of the input set
      given[k] = v;
    }
    auto input = resolveInput(d, given);
    Execution e;
    stampCreated!(Execution, ExecutionId)(e, t, c.caller.user, newResourceId(), nextTime);
    e.commandId = command.id;
    e.commandName = command.name;
    e.catalogId = command.catalogId;
    e.commandVersion = command.version_;
    e.trigger = c.trigger;
    e.secretKeys = d.secretKeys;
    e.input = keyValueLines(maskSecrets(input, e.secretKeys));
    e.runtimeInput = keyValueLines(input);
    e.parameterDefs = command.parameters;
    e.stepDefs = command.steps;
    e.outputDefs = command.outputs;
    e.startedAt = e.createdAt.toStdTime;
    e.deadline = plusSeconds(e.startedAt, command.timeoutSeconds);
    e.inputSetId = setId;
    e.scheduleId = c.scheduleId;
    e.triggerId = c.triggerId;
    e.retryOf = c.retryOf;
    e.note = c.note.strip;
    e.validate();
    repos.executions.save(e);
    emit("execution.started", t, c.caller.user, e.id.value, Json([
        "command": Json(command.id.value), "trigger": Json(cast(string) c.trigger)
      ]));
    auto env = environment(t);
    advance(e, d, input, env);
    save(t, e, c.caller.user);
    return e;
  }

  /// Save after the engine ran; audit the outcome.
  protected void save(TenantId t, ref Execution e, UserId actor) {
    stampUpdated(e, actor, now);
    repos.executions.save(e);
    final switch (e.status) {
    case ExecutionStatus.running:
      break;
    case ExecutionStatus.waiting:
      emit("execution.waiting", t, actor, e.id.value, Json(["step": Json(e.waitingStep)]));
      break;
    case ExecutionStatus.succeeded:
      emit("execution.succeeded", t, actor, e.id.value);
      break;
    case ExecutionStatus.failed:
      emit("execution.failed", t, actor, e.id.value, Json(["message": Json(e.message)]));
      break;
    case ExecutionStatus.cancelled:
      emit("execution.cancelled", t, actor, e.id.value);
      break;
    case ExecutionStatus.timedOut:
      emit("execution.timedOut", t, actor, e.id.value);
      break;
    }
  }

  Execution decide(TenantId t, ExecutionId id, string decision, string note, const Caller caller) {
    caller.require(executeScope);
    auto e = get(t, id, caller);
    auto d = parseDomainEnum!ApprovalDecision(decision, "decision");
    if (!e.isWaiting)
      throw AplException.ruleViolation("rule.notWaiting", e.id.value, cast(string) e.status);
    if (!caller.trusted && e.createdBy == caller.user)
      throw AplException.forbidden("rule.selfApproval");
    // optional approvers of the step: "approvers": "bob, carol"
    auto step = e.definition.steps[cast(size_t) e.currentStep];
    auto approvers = cleanList(step.configValue("approvers").split(","));
    if (!caller.trusted && approvers.length && !approvers.canFind(caller.user.value))
      throw AplException.forbidden("rule.notApprover", approvers.join(", "));
    requireMaxLength(note, 1000, "note");
    auto env = environment(t);
    emit(d == ApprovalDecision.approve ? "execution.approved" : "execution.rejected", t, caller.user, e.id.value,
      Json(["step": Json(step.name), "note": Json(note.strip)]));
    decideApproval(e, e.definition, parseKeyValues(e.runtimeInput, "input"), d == ApprovalDecision.approve,
      caller.user.value, note.strip, env);
    save(t, e, caller.user);
    return e;
  }

  Execution cancel(TenantId t, ExecutionId id, string note, const Caller caller) {
    caller.require(executeScope);
    auto e = get(t, id, caller);
    if (e.isFinished)
      throw AplException.ruleViolation("rule.executionFinished", e.id.value, cast(string) e.status);
    finishAs(t, e, ExecutionStatus.cancelled, "cancelled by " ~ caller.user.value ~ (note.strip.length ? ": "
        ~ note.strip : ""), caller.user);
    return e;
  }

  /// End an unfinished execution (cancel, housekeeping: timeout).
  void finishAs(TenantId t, ref Execution e, ExecutionStatus status, string message, UserId actor) {
    auto runs = e.runs;
    foreach (ref r; runs)
      if (r.status == StepStatus.waiting) {
        r.status = StepStatus.skipped;
        r.finishedAt = now;
      }
    e.setRuns(runs);
    e.finish(status, message, now);
    save(t, e, actor);
  }

  Execution retry(TenantId t, ExecutionId id, const Caller caller) {
    caller.require(executeScope);
    auto old = get(t, id, caller);
    if (!old.isFinished || old.status == ExecutionStatus.succeeded)
      throw AplException.ruleViolation("rule.notRetryable", old.id.value, cast(string) old.status);
    auto masked = parseKeyValues(old.input, "input");
    foreach (k; old.secretKeys)
      if (k in masked && old.inputSetId.length == 0)
        throw AplException.ruleViolation("rule.retrySecrets", k);
    ExecuteCommand c;
    c.tenantId = t;
    c.caller = caller.copy;
    c.commandId = old.commandId.value;
    c.inputSetId = old.inputSetId;
    c.input = old.input.dup; // masked secrets keep the value of the input set
    c.note = old.note;
    c.trigger = ExecutionTrigger.retry;
    c.retryOf = old.id.value;
    return execute(c);
  }

  void remove(TenantId t, ExecutionId id, const Caller caller) {
    caller.require(configureScope);
    auto e = get(t, id, caller);
    if (!e.isFinished)
      throw AplException.ruleViolation("rule.executionUnfinished", e.id.value, cast(string) e.status);
    repos.executions.removeById(t, id);
    emit("execution.deleted", t, caller.user, id.value);
  }

  Execution[] publish(TenantId t, AutomationEvent ev, const Caller caller) {
    caller.require(executeScope);
    ev.type = ev.type.strip;
    requireText(ev.type, "eventType");
    requireMaxLength(ev.type, 200, "eventType");
    if (ev.data.length > 100)
      throw AplException.invalid("error.tooManyValues", "@field.data", "100");
    emit("event.published", t, caller.user, ev.type, Json(["source": Json(ev.source)]));
    Execution[] started;
    foreach (tr; repos.triggers.findAll(t)) {
      bool hit;
      try
        hit = tr.matches(ev);
      catch (AutomationPilotException)
        hit = false; // a broken condition does not stop the others
      if (!hit)
        continue;
      ExecuteCommand c;
      c.tenantId = t;
      c.caller = caller.copy;
      c.commandId = tr.commandId;
      c.inputSetId = tr.inputSetId;
      c.input = keyValueLines(tr.mappedInput(ev));
      c.trigger = ExecutionTrigger.event;
      c.triggerId = tr.id.value;
      c.note = ev.type ~ (ev.source.length ? " from " ~ ev.source : "");
      Execution e;
      try
        e = execute(c);
      catch (AutomationPilotException ex) {
        emit("trigger.failed", t, caller.user, tr.id.value, Json(["message": Json(ex.localized("en"))]));
        continue;
      }
      tr.fired++;
      tr.lastFiredAt = now;
      tr.lastExecutionId = e.id.value;
      repos.triggers.save(tr);
      started ~= e;
    }
    return started;
  }
}
