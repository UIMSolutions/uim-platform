/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An execution: one run of a command. It snapshots the definition of the
/// command at its start (later changes of the command do not affect it),
/// runs the steps in order (see domain.services.engine) and ends
/// succeeded or failed — or it waits at an approval step until someone
/// else than the starter approves (it continues) or rejects (it fails).
/// Waiting executions can be cancelled; the housekeeping times out the
/// ones beyond their deadline. Secret input values are kept only while
/// the execution is unfinished (to resume after an approval); responses
/// and finished executions carry them masked.
module uim.platform.automation_pilot.domain.entities.execution;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// The run of one step.
struct StepRun {
  string name;
  StepKind kind = StepKind.echo;
  StepStatus status = StepStatus.skipped;
  int attempts;
  string[string] output;
  string message;
  long startedAt;
  long finishedAt;
  string decidedBy; /// approval steps
}

struct Execution {
  mixin TenantEntity!ExecutionId;

  CommandId commandId;
  string commandName; /// at the start
  string catalogId;
  string commandVersion;
  ExecutionStatus status = ExecutionStatus.running;
  ExecutionTrigger trigger = ExecutionTrigger.manual;
  string[] input; /// "key=value", secrets masked
  string[] runtimeInput; /// "key=value" incl. secrets; empty once finished
  string[] secretKeys;
  string parameterDefs = "[]"; /// snapshot of the definition (JSON)
  string stepDefs = "[]";
  string outputDefs = "[]";
  string stepRuns = "[]"; /// JSON array of StepRun
  long currentStep; /// index of the next / waiting step
  string[] outputs; /// "key=value" once succeeded
  string message; /// why it failed, was cancelled, …
  long startedAt;
  long finishedAt;
  long deadline; /// std time; running or waiting beyond it → timedOut
  string inputSetId;
  string scheduleId;
  string triggerId;
  string retryOf; /// the execution this one retries
  string note; /// of the starter (e.g. a change ticket)

  bool isFinished() const {
    return .isFinished(status);
  }

  bool isWaiting() const {
    return status == ExecutionStatus.waiting;
  }

  /// The definition snapshot.
  CommandDefinition definition() const {
    return parseDefinition(parameterDefs, stepDefs, outputDefs);
  }

  /// Duration in milliseconds (unfinished: until now).
  long durationMsAt(long now) const {
    auto end = finishedAt > 0 ? finishedAt : now;
    return startedAt > 0 && end > startedAt ? (end - startedAt) / 10_000 : 0;
  }

  StepRun[] runs() const {
    return parseStepRuns(stepRuns);
  }

  void setRuns(const StepRun[] items) {
    stepRuns = stepRunsJson(items).toString;
  }

  /// The waiting approval step ("" if none).
  string waitingStep() const {
    foreach (r; runs)
      if (r.status == StepStatus.waiting)
        return r.name;
    return "";
  }

  /// Progress 0-100 (finished steps of all steps).
  long progressPercent() const {
    if (status == ExecutionStatus.succeeded)
      return 100;
    auto all = runs;
    if (all.length == 0)
      return 0;
    auto done = all.count!(r => r.status != StepStatus.skipped && r.status != StepStatus.waiting);
    return cast(long)(done * 100 / all.length);
  }

  /// Finish: no secrets are kept beyond this point.
  void finish(ExecutionStatus s, string why, long at) {
    status = s;
    message = why;
    finishedAt = at;
    runtimeInput = null;
  }

  void validate() const {
    requireId(id.value, "executionId");
    requireId(commandId.value, "commandId");
    requireMaxLength(message, 4000, "message");
    requireMaxLength(note, 1000, "note");
    requireOptionalId(inputSetId, "inputSetId");
  }
}

// ── step runs ↔ JSON ────────────────────────────────────────────────────────

Json stepRunsJson(const StepRun[] items) @trusted {
  auto a = Json.emptyArray;
  foreach (r; items) {
    auto o = Json.emptyObject;
    o["name"] = r.name;
    o["kind"] = cast(string) r.kind;
    o["status"] = cast(string) r.status;
    o["attempts"] = r.attempts;
    auto out_ = Json.emptyObject;
    foreach (k; r.output.keys.sort)
      out_[k] = r.output[k];
    o["output"] = out_;
    o["message"] = r.message;
    o["startedAt"] = r.startedAt;
    o["finishedAt"] = r.finishedAt;
    if (r.decidedBy.length)
      o["decidedBy"] = r.decidedBy;
    a ~= o;
  }
  return a;
}

StepRun[] parseStepRuns(string text) @trusted {
  StepRun[] items;
  Json j;
  try
    j = parseJsonString(text.strip.length ? text : "[]");
  catch (Exception)
    return items;
  if (j.type != Json.Type.array)
    return items;
  foreach (o; j.get!(Json[])) {
    if (o.type != Json.Type.object)
      continue;
    StepRun r;
    string str(string k) {
      return k in o && o[k].type == Json.Type.string ? o[k].get!string : "";
    }

    long num(string k) {
      return k in o && o[k].type == Json.Type.int_ ? o[k].get!long : 0;
    }

    r.name = str("name");
    r.kind = domainEnumOr!StepKind(str("kind"), StepKind.echo);
    r.status = domainEnumOr!StepStatus(str("status"), StepStatus.skipped);
    r.attempts = cast(int) num("attempts");
    if ("output" in o && o["output"].type == Json.Type.object)
      foreach (string k, v; o["output"])
        r.output[k] = v.type == Json.Type.string ? v.get!string : v.toString;
    r.message = str("message");
    r.startedAt = num("startedAt");
    r.finishedAt = num("finishedAt");
    r.decidedBy = str("decidedBy");
    items ~= r;
  }
  return items;
}

///
unittest {
  Execution e;
  e.id = ExecutionId("e1");
  e.commandId = CommandId("restart-app");
  e.setRuns([StepRun("stop", StepKind.http, StepStatus.succeeded, 1, ["status": "200"]),
      StepRun("ok", StepKind.approval, StepStatus.waiting)]);
  e.validate();
  assert(e.runs.length == 2 && e.runs[0].output["status"] == "200" && e.waitingStep == "ok");
  assert(e.progressPercent == 50 && !e.isFinished);
  e.runtimeInput = ["token=x"];
  e.finish(ExecutionStatus.failed, "rejected", 20_000_000);
  assert(e.isFinished && e.runtimeInput.length == 0);
  e.startedAt = 10_000_000;
  assert(e.durationMsAt(0) == 1000);
  assert(parseStepRuns("garbage").length == 0);
}
