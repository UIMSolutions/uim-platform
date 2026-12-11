/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The definition of a command: its parameters (inputs), its steps and its
/// outputs. Commands keep them as JSON text (what the UI edits and the
/// content export carries):
///
///   parameters  [{"key": "app", "type": "string", "required": true,
///                 "default": "", "description": "…"}]
///   steps       [{"name": "stop", "kind": "http", "onError": "fail",
///                 "retries": 1, "config": {"method": "POST",
///                 "url": "https://api.cf/v3/apps/$(.execution.input.app)/actions/stop"}}]
///   outputs     [{"key": "state", "value": "$(.steps.start.output.state)"}]
///
/// Validation: unique keys and step names, known kinds with their required
/// configuration, references only to declared parameters and to earlier
/// steps. Input values are "key=value" pairs; secrets are masked.
module uim.platform.automation_pilot.domain.services.definitions;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

enum size_t maxParameters = 50;
enum size_t maxSteps = 50;
enum size_t maxOutputs = 50;
enum int maxStepRetries = 3;
/// The text shown instead of a secret value.
enum string maskedValue = "********";

struct ParameterDef {
  string key;
  ParameterType type = ParameterType.string_;
  bool required;
  string defaultValue;
  string description;
}

struct StepDef {
  string name;
  StepKind kind = StepKind.echo;
  string[string] config; /// templates by configuration key
  ErrorPolicy onError = ErrorPolicy.fail;
  int retries;
  string description;

  string configValue(string key, string fallback = "") const {
    if (auto v = key in config)
      return *v;
    return fallback;
  }
}

struct OutputDef {
  string key;
  string value; /// template
}

/// The parsed definition of a command.
struct CommandDefinition {
  ParameterDef[] parameters;
  StepDef[] steps;
  OutputDef[] outputs;

  bool hasApproval() const {
    return steps.any!(s => s.kind == StepKind.approval);
  }

  /// The ids of the commands its command steps run.
  string[] calledCommands() const {
    string[] ids;
    foreach (s; steps)
      if (s.kind == StepKind.command && !ids.canFind(s.configValue("command")))
        ids ~= s.configValue("command");
    return ids;
  }

  ParameterDef parameter(string key) const {
    foreach (p; parameters)
      if (p.key == key)
        return p;
    return ParameterDef.init;
  }

  string[] secretKeys() const {
    return parameters.filter!(p => p.type == ParameterType.secret).map!(p => p.key.idup).array;
  }
}

// ── JSON text ↔ definitions ─────────────────────────────────────────────────

private Json parseJsonText(string text, string field) @trusted {
  auto t = text.strip;
  if (t.length == 0)
    return Json.emptyArray;
  try
    return parseJsonString(t);
  catch (Exception)
    throw AplException.invalid("error.invalidJson", "@field." ~ field);
}

private Json[] jsonArray(string text, string field, size_t max) @trusted {
  auto j = parseJsonText(text, field);
  if (j.type != Json.Type.array)
    throw AplException.invalid("error.jsonArray", "@field." ~ field);
  auto items = j.get!(Json[]);
  if (items.length > max)
    throw AplException.invalid("error.tooManyValues", "@field." ~ field, max.to!string);
  foreach (item; items)
    if (item.type != Json.Type.object)
      throw AplException.invalid("error.jsonArray", "@field." ~ field);
  return items;
}

/// A JSON member as text (numbers and booleans as their text).
private string member(Json o, string key) @trusted {
  if (key !in o)
    return "";
  auto v = o[key];
  final switch (v.type) {
  case Json.Type.string:
    return v.get!string;
  case Json.Type.int_:
  case Json.Type.bigInt:
  case Json.Type.float_:
  case Json.Type.bool_:
    return v.toString;
  case Json.Type.object:
  case Json.Type.array:
    return v.toString;
  case Json.Type.null_:
  case Json.Type.undefined:
    return "";
  }
}

private bool flag(Json o, string key) @trusted {
  return key in o && ((o[key].type == Json.Type.bool_ && o[key].get!bool) || (o[key].type == Json.Type.string
      && truthy(o[key].get!string)));
}

private long integer(Json o, string key, string field) @trusted {
  if (key !in o || o[key].type == Json.Type.null_)
    return 0;
  if (o[key].type == Json.Type.int_)
    return o[key].get!long;
  try
    return member(o, key).strip.to!long;
  catch (Exception)
    throw AplException.invalid("error.invalidValue", "@field." ~ field, member(o, key), "integer");
}

ParameterDef[] parseParameters(string text) {
  ParameterDef[] result;
  foreach (o; jsonArray(text, "parameters", maxParameters)) {
    ParameterDef p;
    p.key = member(o, "key").strip;
    requireId(p.key, "parameterKey");
    if (result.any!(x => x.key == p.key))
      throw AplException.invalid("error.duplicate", "@field.parameterKey", p.key);
    p.type = parseDomainEnumOr!ParameterType(member(o, "type"), ParameterType.string_, "parameterType");
    p.required = flag(o, "required");
    p.defaultValue = member(o, "default");
    p.description = member(o, "description").strip;
    requireMaxLength(p.description, 500, "description");
    if (p.defaultValue.length)
      checkValue(p, p.defaultValue);
    result ~= p;
  }
  return result;
}

StepDef[] parseSteps(string text) @trusted {
  StepDef[] result;
  foreach (o; jsonArray(text, "steps", maxSteps)) {
    StepDef s;
    s.name = member(o, "name").strip;
    requireId(s.name, "stepName");
    if (result.any!(x => x.name == s.name))
      throw AplException.invalid("error.duplicate", "@field.stepName", s.name);
    s.kind = parseDomainEnum!StepKind(member(o, "kind"), "stepKind");
    s.onError = parseDomainEnumOr!ErrorPolicy(member(o, "onError"), ErrorPolicy.fail, "onError");
    s.retries = cast(int) integer(o, "retries", "retries");
    requireRange(s.retries, 0, maxStepRetries, "retries");
    s.description = member(o, "description").strip;
    if ("config" in o && o["config"].type == Json.Type.object)
      foreach (string k, v; o["config"])
        s.config[k] = member(o["config"], k);
    else if ("config" in o && o["config"].type != Json.Type.null_)
      throw AplException.invalid("error.jsonObject", "@field.config");
    result ~= s;
  }
  return result;
}

OutputDef[] parseOutputs(string text) {
  OutputDef[] result;
  foreach (o; jsonArray(text, "outputs", maxOutputs)) {
    OutputDef d;
    d.key = member(o, "key").strip;
    requireId(d.key, "outputKey");
    if (result.any!(x => x.key == d.key))
      throw AplException.invalid("error.duplicate", "@field.outputKey", d.key);
    d.value = member(o, "value");
    result ~= d;
  }
  return result;
}

Json parametersJson(const ParameterDef[] parameters) {
  auto a = Json.emptyArray;
  foreach (p; parameters) {
    auto o = Json.emptyObject;
    o["key"] = p.key;
    o["type"] = cast(string) p.type;
    o["required"] = p.required;
    if (p.defaultValue.length)
      o["default"] = p.defaultValue;
    if (p.description.length)
      o["description"] = p.description;
    a ~= o;
  }
  return a;
}

Json stepsJson(const StepDef[] steps) @trusted {
  auto a = Json.emptyArray;
  foreach (s; steps) {
    auto o = Json.emptyObject;
    o["name"] = s.name;
    o["kind"] = cast(string) s.kind;
    if (s.description.length)
      o["description"] = s.description;
    o["onError"] = cast(string) s.onError;
    o["retries"] = s.retries;
    auto c = Json.emptyObject;
    foreach (k; s.config.keys.sort)
      c[k] = s.config[k];
    o["config"] = c;
    a ~= o;
  }
  return a;
}

Json outputsJson(const OutputDef[] outputs) {
  auto a = Json.emptyArray;
  foreach (d; outputs)
    a ~= Json(["key": Json(d.key), "value": Json(d.value)]);
  return a;
}

/// Parse and validate the three parts; throws invalid. The step references
/// must name declared parameters and earlier steps.
CommandDefinition parseDefinition(string parameters, string steps, string outputs) {
  CommandDefinition d;
  d.parameters = parseParameters(parameters);
  d.steps = parseSteps(steps);
  d.outputs = parseOutputs(outputs);
  if (d.steps.length == 0)
    throw AplException.invalid("error.stepsRequired");
  string[] earlier;
  foreach (s; d.steps) {
    checkStepConfig(s);
    foreach (k, v; s.config)
      checkReferences(d, v, earlier, "config");
    earlier ~= s.name;
  }
  foreach (o; d.outputs)
    checkReferences(d, o.value, earlier, "outputs");
  return d;
}

/// The configuration a step kind needs.
void checkStepConfig(const StepDef s) {
  void required(string key) {
    if (s.configValue(key).strip.length == 0)
      throw AplException.invalid("error.stepConfig", s.name, cast(string) s.kind, key);
  }

  final switch (s.kind) {
  case StepKind.echo:
    break;
  case StepKind.http:
    required("url");
    auto method = s.configValue("method", "GET").strip.toUpper;
    if (!httpMethods.canFind(method))
      throw AplException.invalid("error.invalidValue", "@field.method", method, httpMethods.join(", "));
    auto expected = s.configValue("expectedStatus").strip;
    if (expected.length && templateReferences(expected).length == 0) {
      foreach (part; expected.split(","))
        try
          requireRange(part.strip.to!long, 100, 599, "expectedStatus");
        catch (ConvException)
          throw AplException.invalid("error.invalidValue", "@field.expectedStatus", expected, "100-599");
    }
    break;
  case StepKind.condition:
    required("expression");
    parseCondition(s.configValue("expression"));
    auto otherwise = s.configValue("otherwise", "fail");
    if (!["fail", "stop"].canFind(otherwise))
      throw AplException.invalid("error.invalidValue", "@field.otherwise", otherwise, "fail, stop");
    break;
  case StepKind.command:
    required("command");
    requireId(s.configValue("command"), "commandId");
    break;
  case StepKind.approval:
    if (s.onError != ErrorPolicy.fail || s.retries != 0)
      throw AplException.invalid("error.approvalPolicy", s.name);
    break;
  case StepKind.fail:
    break;
  }
}

/// References of a template: inputs must be declared, steps earlier.
private void checkReferences(const CommandDefinition d, string text, const string[] earlier, string field) {
  foreach (r; templateReferences(text, field)) {
    auto parts = r.path.split(".");
    if (parts[0] == "execution") {
      if (parts.length == 3 && parts[1] == "input") {
        if (d.parameter(parts[2]).key.length == 0)
          throw AplException.invalid("error.unknownParameter", parts[2]);
      } else if (!(parts.length == 2 && ["id", "tenant", "startedBy", "command"].canFind(parts[1])))
        throw AplException.invalid("error.invalidReference", "@field." ~ field, "$(." ~ r.path ~ ")");
    } else if (parts[0] == "steps") {
      if (parts.length < 3 || !earlier.canFind(parts[1]))
        throw AplException.invalid("error.unknownStep", parts.length > 1 ? parts[1] : r.path);
      if (!(parts[2] == "status" && parts.length == 3) && !(parts[2] == "output" && parts.length == 4))
        throw AplException.invalid("error.invalidReference", "@field." ~ field, "$(." ~ r.path ~ ")");
    } else
      throw AplException.invalid("error.invalidReference", "@field." ~ field, "$(." ~ r.path ~ ")");
  }
}

// ── input values ────────────────────────────────────────────────────────────

/// "key=value" lines → map (the value may contain "="); throws invalid.
string[string] parseKeyValues(const string[] lines, string field = "values") {
  string[string] values;
  foreach (line; lines) {
    auto l = line.strip;
    if (l.length == 0 || l[0] == '#')
      continue;
    auto eq = l.indexOf('=');
    if (eq <= 0)
      throw AplException.invalid("error.keyValue", "@field." ~ field, l);
    auto key = l[0 .. eq].strip;
    requireId(key, "parameterKey");
    values[key] = l[eq + 1 .. $].strip;
  }
  return values;
}

/// map → sorted "key=value" lines.
string[] keyValueLines(const string[string] values) {
  return values.keys.sort.map!(k => k ~ "=" ~ values[k]).array;
}

/// Is the value valid for the parameter type? Throws invalid.
void checkValue(const ParameterDef p, string value) @trusted {
  final switch (p.type) {
  case ParameterType.string_:
  case ParameterType.secret:
    break;
  case ParameterType.number:
    try
      value.strip.to!double;
    catch (Exception)
      throw AplException.invalid("error.inputType", p.key, value, "number");
    break;
  case ParameterType.boolean_:
    if (!["true", "false"].canFind(value.strip.toLower))
      throw AplException.invalid("error.inputType", p.key, value, "boolean");
    break;
  case ParameterType.json:
    try
      parseJsonString(value);
    catch (Exception)
      throw AplException.invalid("error.inputType", p.key, value.length > 40 ? value[0 .. 40] ~ "…" : value, "json");
    break;
  }
  requireMaxLength(value, 64 * 1024, "value");
}

/// The input of an execution: declared parameters only, defaults applied,
/// required ones present, types checked.
string[string] resolveInput(const CommandDefinition d, const string[string] given) {
  foreach (k; given.keys)
    if (d.parameter(k).key.length == 0)
      throw AplException.invalid("error.unknownInput", k);
  string[string] input;
  foreach (p; d.parameters) {
    auto v = p.key in given;
    string value = v !is null ? *v : p.defaultValue;
    if (value.length == 0) {
      if (p.required)
        throw AplException.invalid("error.inputRequired", p.key);
      continue;
    }
    if (p.type == ParameterType.boolean_)
      value = value.strip.toLower;
    checkValue(p, value);
    input[p.key] = value;
  }
  return input;
}

/// The values with the secrets masked (responses, stored executions).
string[string] maskSecrets(const string[string] values, const string[] secretKeys) {
  string[string] masked;
  foreach (k, v; values)
    masked[k] = secretKeys.canFind(k) && v.length ? maskedValue : v;
  return masked;
}

///
unittest {
  auto d = parseDefinition(`[{"key":"app","required":true},{"key":"count","type":"number","default":"1"},
      {"key":"token","type":"secret"}]`,
    `[{"name":"stop","kind":"http","config":{"method":"post","url":"https://cf/$(.execution.input.app)/stop"}},
      {"name":"check","kind":"condition","config":{"expression":"$(.steps.stop.output.status) == 200"}},
      {"name":"note","kind":"echo","onError":"continue","config":{"text":"$(.execution.input.app) stopped"}}]`,
    `[{"key":"status","value":"$(.steps.stop.output.status)"}]`);
  assert(d.parameters.length == 3 && d.steps[0].kind == StepKind.http && d.steps[2].onError == ErrorPolicy.continue_);
  assert(d.secretKeys == ["token"] && !d.hasApproval && d.outputs[0].key == "status");
  assert(parseDefinition(parametersJson(d.parameters).toString, stepsJson(d.steps).toString, `[]`).steps[1].configValue("expression").startsWith("$("));
  // references: undeclared inputs and later steps are refused
  assert(failsWith(AplErrorKind.invalid, () { parseDefinition(`[]`, `[{"name":"a","kind":"echo","config":{"x":"$(.execution.input.app)"}}]`, ``); }));
  assert(failsWith(AplErrorKind.invalid, () {
      parseDefinition(``, `[{"name":"a","kind":"echo","config":{"x":"$(.steps.b.output.y)"}},{"name":"b","kind":"echo"}]`, ``);
    }));
  assert(failsWith(AplErrorKind.invalid, () { parseDefinition(``, `[{"name":"a","kind":"http","config":{}}]`, ``); }), "url");
  assert(failsWith(AplErrorKind.invalid, () { parseDefinition(``, `[{"name":"a","kind":"script"}]`, ``); }));
  assert(failsWith(AplErrorKind.invalid, () { parseDefinition(``, `[]`, ``); }), "a step is required");
  assert(failsWith(AplErrorKind.invalid, () { parseDefinition(``, `[{"name":"a","kind":"echo"},{"name":"a","kind":"echo"}]`, ``); }));
  assert(failsWith(AplErrorKind.invalid, () { parseDefinition(``, `{"name":"a"}`, ``); }), "an array");
  assert(failsWith(AplErrorKind.invalid, () { parseDefinition(``, `[{"name":"a","kind":"approval","retries":1}]`, ``); }));
  assert(failsWith(AplErrorKind.invalid, () { parseDefinition(`[{"key":"n","type":"number","default":"x"}]`, `[{"name":"a","kind":"echo"}]`, ``); }));

  // inputs
  auto given = parseKeyValues(["app=shop", "token = a=b", "# comment", ""]);
  assert(given["token"] == "a=b");
  auto input = resolveInput(d, given);
  assert(input == ["app": "shop", "count": "1", "token": "a=b"]);
  assert(maskSecrets(input, d.secretKeys)["token"] == maskedValue && maskSecrets(input, d.secretKeys)["app"] == "shop");
  assert(keyValueLines(input) == ["app=shop", "count=1", "token=a=b"]);
  assert(failsWith(AplErrorKind.invalid, () { resolveInput(d, ["count": "2"]); }), "app is required");
  assert(failsWith(AplErrorKind.invalid, () { resolveInput(d, ["app": "x", "count": "many"]); }), "number");
  assert(failsWith(AplErrorKind.invalid, () { resolveInput(d, ["app": "x", "region": "eu"]); }), "undeclared");
  assert(failsWith(AplErrorKind.invalid, () { parseKeyValues(["novalue"]); }));
}
