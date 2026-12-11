/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The execution engine: runs the steps of an execution in order from its
/// current step until it is finished or waits at an approval step.
///
///   echo       outputs = the evaluated configuration values
///   http       method, url, body, "header.<name>"; outputs status, body;
///              fails unless the status is expectedStatus (default 2xx)
///   condition  expression true → succeeded; false → fails (otherwise=fail)
///              or ends the execution successfully (otherwise=stop)
///   command    runs another command ("input.<key>" templates) inline; its
///              outputs become the outputs of the step (no approvals, at
///              most maxCallDepth levels)
///   approval   the execution waits (decided by someone else)
///   fail       fails with the evaluated message
///
/// A failed step is retried `retries` times; onError=continue marks it
/// failed and goes on. The engine is pure: HTTP, the definitions of called
/// commands and the clock come from the StepEnvironment.
module uim.platform.automation_pilot.domain.services.engine;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

enum int maxCallDepth = 5;

/// An outbound HTTP request of an http step.
struct HttpCall {
  string method = "GET";
  string url;
  string body_;
  string[string] headers;
}

/// Its reply; error is set if no reply was received.
struct HttpReply {
  int status;
  string body_;
  string error;
}

/// What the engine needs from outside (bound by the application layer).
struct StepEnvironment {
  HttpReply delegate(HttpCall) @safe http;
  /// The definition of a called command (throws notFound).
  CommandDefinition delegate(string commandId) @safe definitionOf;
  long delegate() @safe now;
}

private struct StepOutcome {
  StepStatus status = StepStatus.succeeded;
  string[string] output;
  string message;
  bool stop; /// condition with otherwise=stop
}

private StepOutcome failed(string message, string[string] output = null) {
  StepOutcome o;
  o.status = StepStatus.failed;
  o.message = message;
  o.output = output;
  return o;
}

/// The expression context of an execution: input, execution facts and the
/// status and outputs of the steps that ran.
ExpressionContext executionContext(const Execution e, const string[string] input, const StepRun[] runs) {
  ExpressionContext c;
  foreach (k, v; input)
    c[inputPath(k)] = v;
  c["execution.id"] = e.id.value;
  c["execution.tenant"] = e.tenantId.value;
  c["execution.startedBy"] = e.createdBy.value;
  c["execution.command"] = e.commandId.value;
  foreach (r; runs)
    addRun(c, r);
  return c;
}

private void addRun(ref ExpressionContext c, const StepRun r) {
  c[stepStatusPath(r.name)] = cast(string) r.status;
  foreach (k, v; r.output)
    c[stepOutputPath(r.name, k)] = v;
}

private StepOutcome executeStep(const StepDef s, const ExpressionContext ctx, ref StepEnvironment env, int depth) @trusted {
  string cfg(string key, string fallback = "") {
    return evaluateTemplate(s.configValue(key, fallback), ctx);
  }

  final switch (s.kind) {
  case StepKind.echo:
    StepOutcome o;
    foreach (k, v; s.config)
      o.output[k] = evaluateTemplate(v, ctx);
    return o;
  case StepKind.http:
    HttpCall call;
    call.method = cfg("method", "GET").strip.toUpper;
    call.url = cfg("url").strip;
    call.body_ = cfg("body");
    foreach (k, v; s.config)
      if (k.startsWith("header.") && k.length > 7)
        call.headers[k[7 .. $]] = evaluateTemplate(v, ctx);
    if (!(call.url.startsWith("http://") || call.url.startsWith("https://")))
      return failed("invalid URL '" ~ call.url ~ "'");
    auto reply = env.http(call);
    string[string] output = ["status": reply.status.to!string, "body": reply.body_];
    if (reply.error.length)
      return failed(call.method ~ " " ~ call.url ~ ": " ~ reply.error, output);
    auto expected = cfg("expectedStatus").strip;
    bool ok;
    if (expected.length == 0)
      ok = reply.status >= 200 && reply.status < 300;
    else
      ok = expected.split(",").map!(x => x.strip).canFind(reply.status.to!string);
    if (!ok)
      return failed(call.method ~ " " ~ call.url ~ " returned HTTP " ~ reply.status.to!string, output);
    StepOutcome o;
    o.output = output;
    return o;
  case StepKind.condition:
    bool result;
    try
      result = evaluateCondition(s.configValue("expression"), ctx);
    catch (AutomationPilotException ex)
      return failed(ex.localized("en"));
    StepOutcome o;
    o.output["result"] = result ? "true" : "false";
    if (result)
      return o;
    if (s.configValue("otherwise", "fail") == "stop") {
      o.stop = true;
      o.message = "condition is false: the command ends here";
      return o;
    }
    auto text = cfg("message");
    return failed(text.length ? text : "condition is false: " ~ s.configValue("expression"), o.output);
  case StepKind.command:
    auto id = s.configValue("command");
    if (depth >= maxCallDepth)
      return failed("commands call each other deeper than " ~ maxCallDepth.to!string ~ " levels");
    CommandDefinition d;
    string[string] input;
    try {
      d = env.definitionOf(id);
      if (d.hasApproval)
        return failed("command '" ~ id ~ "' waits for approvals and cannot be called by another command");
      string[string] given;
      foreach (k, v; s.config)
        if (k.startsWith("input.") && k.length > 6)
          given[k[6 .. $]] = evaluateTemplate(v, ctx);
      input = resolveInput(d, given);
    } catch (AutomationPilotException ex)
      return failed(ex.localized("en"));
    ExpressionContext inner;
    foreach (k, v; input)
      inner[inputPath(k)] = v;
    foreach (k; ["execution.id", "execution.tenant", "execution.startedBy"])
      if (auto v = k in ctx)
        inner[k] = *v;
    inner["execution.command"] = id;
    foreach (step; d.steps) {
      int attempts;
      auto o = executeWithRetries(step, inner, env, depth + 1, attempts);
      addRun(inner, StepRun(step.name, step.kind, o.status, attempts, o.output));
      if (o.status == StepStatus.failed && step.onError == ErrorPolicy.fail)
        return failed(id ~ "/" ~ step.name ~ ": " ~ o.message);
      if (o.stop)
        break;
    }
    StepOutcome o;
    foreach (out_; d.outputs)
      o.output[out_.key] = evaluateTemplate(out_.value, inner);
    return o;
  case StepKind.approval:
    StepOutcome o;
    o.status = StepStatus.waiting;
    o.message = cfg("message", "waiting for approval");
    return o;
  case StepKind.fail:
    auto text = cfg("message");
    return failed(text.length ? text : "failed by step '" ~ s.name ~ "'");
  }
}

private StepOutcome executeWithRetries(const StepDef s, const ExpressionContext ctx, ref StepEnvironment env, int depth,
  out int attempts) {
  StepOutcome o;
  foreach (attempt; 0 .. s.retries + 1) {
    attempts = attempt + 1;
    o = executeStep(s, ctx, env, depth);
    if (o.status != StepStatus.failed)
      break;
  }
  return o;
}

/// Run the steps of the execution from its current step. `input` are the
/// full input values (with secrets). Afterwards the execution waits, or it
/// is finished (succeeded with its outputs, or failed).
void advance(ref Execution e, const CommandDefinition d, const string[string] input, ref StepEnvironment env) {
  auto runs = e.runs;
  if (runs.length != d.steps.length) {
    runs = null;
    foreach (s; d.steps)
      runs ~= StepRun(s.name, s.kind, StepStatus.skipped);
  }
  auto ctx = executionContext(e, input, runs[0 .. min(cast(size_t) e.currentStep, runs.length)]);
  bool stopped;
  for (size_t i = cast(size_t) e.currentStep; i < d.steps.length; i++) {
    auto s = d.steps[i];
    auto started = env.now();
    int attempts;
    auto o = executeWithRetries(s, ctx, env, 0, attempts);
    runs[i] = StepRun(s.name, s.kind, o.status, attempts, o.output, o.message, started,
      o.status == StepStatus.waiting ? 0 : env.now());
    e.currentStep = i;
    if (o.status == StepStatus.waiting) {
      e.status = ExecutionStatus.waiting;
      e.message = o.message;
      e.setRuns(runs);
      return;
    }
    addRun(ctx, runs[i]);
    if (o.status == StepStatus.failed && s.onError == ErrorPolicy.fail) {
      e.setRuns(runs);
      e.currentStep = i;
      e.finish(ExecutionStatus.failed, s.name ~ ": " ~ o.message, env.now());
      return;
    }
    if (o.stop) {
      stopped = true;
      break;
    }
  }
  e.setRuns(runs);
  e.currentStep = d.steps.length;
  e.outputs = evaluateOutputs(d, ctx, e.secretKeys);
  e.status = ExecutionStatus.running; // finish below
  e.finish(ExecutionStatus.succeeded, stopped ? "ended by a condition" : "", env.now());
}

/// The outputs of a command ("key=value"); outputs referencing secret
/// inputs are masked.
string[] evaluateOutputs(const CommandDefinition d, const ExpressionContext ctx, const string[] secretKeys) {
  string[] lines;
  foreach (o; d.outputs) {
    auto secret = templateReferences(o.value).any!(r => secretKeys.any!(k => r.path == inputPath(k)));
    lines ~= o.key ~ "=" ~ (secret ? maskedValue : evaluateTemplate(o.value, ctx));
  }
  return lines;
}

/// Decide the waiting approval step: approved → the next steps run;
/// rejected → the execution fails.
void decideApproval(ref Execution e, const CommandDefinition d, const string[string] input, bool approve,
  string decidedBy, string note, ref StepEnvironment env) {
  auto runs = e.runs;
  auto i = cast(size_t) e.currentStep;
  if (!e.isWaiting || i >= runs.length || runs[i].status != StepStatus.waiting)
    throw AplException.ruleViolation("rule.notWaiting", e.id.value, cast(string) e.status);
  runs[i].status = approve ? StepStatus.approved : StepStatus.rejected;
  runs[i].decidedBy = decidedBy;
  runs[i].finishedAt = env.now();
  if (note.length)
    runs[i].output["note"] = note;
  runs[i].output["decidedBy"] = decidedBy;
  e.setRuns(runs);
  if (!approve) {
    e.finish(ExecutionStatus.failed, runs[i].name ~ ": rejected by " ~ decidedBy ~ (note.length ? " (" ~ note ~ ")" : ""),
      env.now());
    return;
  }
  e.status = ExecutionStatus.running;
  e.message = "";
  e.currentStep = i + 1;
  advance(e, d, input, env);
}

///
unittest {
  int calls;
  StepEnvironment env;
  env.now = () => 1000L;
  env.http = (HttpCall c) { calls++; return HttpReply(c.url.endsWith("/down") ? 503 : 200, `{"state":"STARTED"}`); };
  CommandDefinition helper = parseDefinition(`[{"key":"who","required":true}]`,
    `[{"name":"greet","kind":"echo","config":{"text":"hello $(.execution.input.who)"}}]`,
    `[{"key":"greeting","value":"$(.steps.greet.output.text)"}]`);
  env.definitionOf = (string id) {
    if (id == "greet")
      return helper;
    throw AplException.notFound("command", id);
  };
  auto d = parseDefinition(`[{"key":"app","required":true},{"key":"token","type":"secret"}]`,
    `[{"name":"stop","kind":"http","config":{"method":"POST","url":"https://cf/$(.execution.input.app)/stop","header.Authorization":"Bearer $(.execution.input.token)"}},
      {"name":"ok","kind":"approval","config":{"message":"restart $(.execution.input.app)?"}},
      {"name":"hello","kind":"command","config":{"command":"greet","input.who":"$(.execution.input.app)"}},
      {"name":"check","kind":"condition","config":{"expression":"$(.steps.stop.output.status) == 200"}}]`,
    `[{"key":"greeting","value":"$(.steps.hello.output.greeting)"},{"key":"t","value":"$(.execution.input.token)"}]`);
  Execution e;
  e.id = ExecutionId("e1");
  e.commandId = CommandId("restart");
  e.secretKeys = d.secretKeys;
  auto input = ["app": "shop", "token": "geheim"];
  advance(e, d, input, env);
  assert(e.status == ExecutionStatus.waiting && e.waitingStep == "ok" && e.message == "restart shop?" && calls == 1);
  decideApproval(e, d, input, true, "bob", "", env);
  assert(e.status == ExecutionStatus.succeeded, e.message);
  assert(e.outputs == ["greeting=hello shop", "t=" ~ maskedValue] && e.progressPercent == 100);
  assert(e.runs[1].decidedBy == "bob" && e.runs[2].output["greeting"] == "hello shop");
  // rejection
  Execution r;
  r.id = ExecutionId("e2");
  advance(r, d, input, env);
  decideApproval(r, d, input, false, "bob", "not now", env);
  assert(r.status == ExecutionStatus.failed && r.message.canFind("rejected by bob"));
  assert(failsWith(AplErrorKind.ruleViolation, () { decideApproval(r, d, input, true, "bob", "", env); }));
  // failures, retries, continue and stop
  auto f = parseDefinition(``, `[{"name":"down","kind":"http","retries":2,"onError":"continue","config":{"url":"https://x/down"}},
      {"name":"gate","kind":"condition","config":{"expression":"$(.steps.down.status) == failed","otherwise":"stop"}},
      {"name":"bad","kind":"fail","config":{"message":"down: $(.steps.down.output.status)"}}]`, ``);
  Execution x;
  calls = 0;
  advance(x, f, null, env);
  assert(calls == 3 && x.runs[0].attempts == 3 && x.runs[0].status == StepStatus.failed);
  assert(x.status == ExecutionStatus.failed && x.message == "bad: down: 503", x.message);
  auto s = parseDefinition(``, `[{"name":"gate","kind":"condition","config":{"expression":"1 == 2","otherwise":"stop"}},
      {"name":"never","kind":"fail"}]`, ``);
  Execution y;
  advance(y, s, null, env);
  assert(y.status == ExecutionStatus.succeeded && y.runs[1].status == StepStatus.skipped);
  // unknown called command
  auto u = parseDefinition(``, `[{"name":"call","kind":"command","config":{"command":"ghost"}}]`, ``);
  Execution z;
  advance(z, u, null, env);
  assert(z.status == ExecutionStatus.failed && z.message.canFind("ghost"));
}
