/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A command: a parameterized sequence of steps (see domain.services
/// .definitions) in a catalog. Executing a command creates an execution.
/// Built-in commands cannot be changed (copy them); deprecated commands
/// still run but are flagged in the UI.
module uim.platform.automation_pilot.domain.entities.command;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

enum long maxTimeoutSeconds = 86_400;

struct Command {
  mixin TenantEntity!CommandId;

  string catalogId;
  string name;
  string description;
  string version_ = "1.0.0";
  string parameters = "[]"; /// JSON array of ParameterDef
  string steps = "[]"; /// JSON array of StepDef
  string outputs = "[]"; /// JSON array of OutputDef
  long timeoutSeconds = 600;
  string[] labels;
  bool deprecated_;
  bool builtIn;

  /// The parsed definition (throws invalid).
  CommandDefinition definition() const {
    return parseDefinition(parameters, steps, outputs);
  }

  /// Validate and normalize the JSON texts of the definition.
  void normalize() {
    auto d = definition();
    parameters = parametersJson(d.parameters).toString;
    steps = stepsJson(d.steps).toString;
    outputs = outputsJson(d.outputs).toString;
  }

  void validate() const {
    requireId(id.value, "commandId");
    requireId(catalogId, "catalogId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireSemVer(version_);
    requireRange(timeoutSeconds, 1, maxTimeoutSeconds, "timeoutSeconds");
    requireLabels(labels);
    requireMaxLength(parameters ~ steps ~ outputs, 256 * 1024, "definition");
    auto d = definition();
    foreach (c; d.calledCommands)
      if (c == id.value)
        throw AplException.invalid("error.commandCallsItself", c);
  }
}

///
unittest {
  Command c;
  c.id = CommandId("restart-app");
  c.catalogId = "cf-operations";
  c.name = "Restart application";
  assert(failsWith(AplErrorKind.invalid, () { c.validate(); }), "steps required");
  c.parameters = `[{"key":"app","required":true}]`;
  c.steps = `[{"name":"restart","kind":"echo","config":{"text":"restart $(.execution.input.app)"}}]`;
  c.normalize();
  c.validate();
  assert(c.definition.parameters[0].required && c.steps.canFind("\"onError\":\"fail\""));
  c.steps = `[{"name":"again","kind":"command","config":{"command":"restart-app"}}]`;
  assert(failsWith(AplErrorKind.invalid, () { c.validate(); }));
}
