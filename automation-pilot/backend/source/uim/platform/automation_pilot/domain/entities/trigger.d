/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A trigger starts a command when a matching event is published (like
/// the event triggers of SAP Automation Pilot, e.g. from SAP Alert
/// Notification). It matches the event type (exact, or a prefix ending in
/// "*"), optionally the source, and an optional condition over the event
/// ($(.event.type), $(.event.source), $(.event.data.<key>)). The input of
/// the execution comes from the input set and the mapping ("key=template").
module uim.platform.automation_pilot.domain.entities.trigger;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// A published event.
struct AutomationEvent {
  string type;
  string source;
  string[string] data;

  /// The expression context of the event.
  ExpressionContext context() const {
    ExpressionContext c;
    c["event.type"] = type;
    c["event.source"] = source;
    foreach (k, v; data)
      c["event.data." ~ k] = v;
    return c;
  }
}

struct Trigger {
  mixin TenantEntity!TriggerId;

  string name;
  string description;
  string eventType; /// "alert.cpu" or "alert.*"
  string source; /// "" = any
  string condition; /// "" = always
  string commandId;
  string inputSetId;
  string[] inputMapping; /// "key=template"
  bool active = true;
  long fired;
  long lastFiredAt;
  string lastExecutionId;

  /// Does the event match type, source and condition?
  bool matches(const AutomationEvent e) const {
    if (!active)
      return false;
    auto t = eventType.strip;
    if (t.endsWith("*")) {
      if (!e.type.startsWith(t[0 .. $ - 1]))
        return false;
    } else if (e.type != t)
      return false;
    if (source.strip.length && source.strip != e.source)
      return false;
    return condition.strip.length == 0 || evaluateCondition(condition, e.context);
  }

  /// The mapped input values of an event.
  string[string] mappedInput(const AutomationEvent e) const {
    string[string] values;
    auto ctx = e.context;
    foreach (k, v; parseKeyValues(inputMapping, "inputMapping"))
      values[k] = evaluateTemplate(v, ctx);
    return values;
  }

  void validate() const {
    requireId(id.value, "triggerId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireText(eventType, "eventType");
    requireMaxLength(eventType, 200, "eventType");
    if (eventType.strip.canFind(' ') || eventType.strip[0 .. $ - 1].canFind('*'))
      throw AplException.invalid("error.invalidValue", "@field.eventType", eventType, "a.b.c, a.*");
    requireMaxLength(source, 200, "source");
    requireMaxLength(condition, 1000, "condition");
    requireId(commandId, "commandId");
    requireOptionalId(inputSetId, "inputSetId");
    if (condition.strip.length)
      checkEventReferences(condition, "condition");
    foreach (k, v; parseKeyValues(inputMapping, "inputMapping"))
      checkEventReferences(v, "inputMapping");
  }
}

/// Templates of triggers reference the event only.
private void checkEventReferences(string text, string field) {
  foreach (r; templateReferences(text, field))
    if (!(r.path == "event.type" || r.path == "event.source" || (r.path.startsWith("event.data.") && r.path.length > 11)))
      throw AplException.invalid("error.invalidReference", "@field." ~ field, "$(." ~ r.path ~ ")");
}

///
unittest {
  Trigger t;
  t.id = TriggerId("cpu");
  t.name = "High CPU";
  t.eventType = "alert.*";
  t.condition = "$(.event.data.severity) == CRITICAL";
  t.commandId = "restart-app";
  t.inputMapping = ["app=$(.event.data.app)"];
  t.validate();
  auto e = AutomationEvent("alert.cpu", "monitoring", ["severity": "CRITICAL", "app": "shop"]);
  assert(t.matches(e) && t.mappedInput(e) == ["app": "shop"]);
  e.data["severity"] = "INFO";
  assert(!t.matches(e));
  t.condition = "";
  t.source = "other";
  assert(!t.matches(e));
  t.source = "";
  assert(t.matches(AutomationEvent("alert.disk")) && !t.matches(AutomationEvent("deploy.done")));
  t.active = false;
  assert(!t.matches(e));
  t.inputMapping = ["app=$(.execution.input.x)"];
  assert(failsWith(AplErrorKind.invalid, () { t.validate(); }));
  t.inputMapping = null;
  t.eventType = "a*b";
  assert(failsWith(AplErrorKind.invalid, () { t.validate(); }));
}
