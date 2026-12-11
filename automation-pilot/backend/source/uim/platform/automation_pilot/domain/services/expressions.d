/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The expression language of commands (in the style of SAP Automation
/// Pilot): templates with references and simple conditions.
///
///   $(.execution.input.<key>)          an input value of the execution
///   $(.execution.id), $(.execution.tenant), $(.execution.startedBy)
///   $(.steps.<step>.output.<key>)      an output of an earlier step
///   $(.steps.<step>.status)            succeeded | failed | skipped | approved …
///   $(.event.type), $(.event.source), $(.event.data.<key>)   (trigger mappings)
///
/// A reference to an unknown value yields "". A condition compares two
/// operands with ==, !=, <, <=, >, >= (numerically if both are numbers) or
/// with contains / startsWith / endsWith; a single operand is true unless it
/// is empty, "false" or "0". Literals may be quoted ('text' or "text").
module uim.platform.automation_pilot.domain.services.expressions;

import std.uni : icmp;
import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// The values a template can reference, keyed by their path without the
/// leading dot ("execution.input.app", "steps.get.output.status").
alias ExpressionContext = string[string];

/// A reference found in a template.
struct TemplateReference {
  string path; /// "execution.input.app"
  size_t start; /// index of "$(" in the template
  size_t end; /// index after ")"
}

/// The references of a template; throws invalid for an unterminated "$(".
TemplateReference[] templateReferences(string text, string field = "template") {
  TemplateReference[] refs;
  size_t i;
  while (i + 1 < text.length) {
    if (text[i] == '$' && text[i + 1] == '(') {
      auto close = text.indexOf(')', i + 2);
      if (close < 0)
        throw AplException.invalid("error.unterminatedReference", "@field." ~ field, text.length > 80 ? text[0 .. 80] : text);
      auto inner = text[i + 2 .. close].strip;
      if (inner.length < 2 || inner[0] != '.' || inner.canFind(' '))
        throw AplException.invalid("error.invalidReference", "@field." ~ field, text[i .. close + 1]);
      refs ~= TemplateReference(inner[1 .. $], i, close + 1);
      i = close + 1;
    } else
      i++;
  }
  return refs;
}

/// Replace the references of a template by their values.
string evaluateTemplate(string text, const ExpressionContext context) {
  auto refs = templateReferences(text);
  if (refs.length == 0)
    return text;
  string result;
  size_t last;
  foreach (r; refs) {
    result ~= text[last .. r.start];
    if (auto v = r.path in context)
      result ~= *v;
    last = r.end;
  }
  return result ~ text[last .. $];
}

/// The comparison operators of conditions, longest first.
private enum string[] symbolOperators = ["==", "!=", "<=", ">=", "<", ">"];
private enum string[] wordOperators = ["contains", "startsWith", "endsWith"];

/// A parsed condition: left [operator right].
struct Condition {
  string left;
  string operator; /// "" = truthiness of left
  string right;
}

/// Split a condition at its operator (outside quotes and references).
Condition parseCondition(string expression) {
  auto e = expression.strip;
  if (e.length == 0)
    throw AplException.invalid("error.required", "@field.expression");
  templateReferences(e, "expression"); // syntax of the references
  bool quoted;
  char quote;
  int depth;
  for (size_t i = 0; i < e.length; i++) {
    auto c = e[i];
    if (quoted) {
      if (c == quote)
        quoted = false;
      continue;
    }
    if (c == '\'' || c == '"') {
      quoted = true;
      quote = c;
      continue;
    }
    if (c == '$' && i + 1 < e.length && e[i + 1] == '(') {
      depth++;
      i++;
      continue;
    }
    if (c == ')' && depth > 0) {
      depth--;
      continue;
    }
    if (depth > 0)
      continue;
    foreach (op; symbolOperators)
      if (e[i .. $].startsWith(op))
        return Condition(e[0 .. i].strip, op, e[i + op.length .. $].strip);
    if (c == ' ')
      foreach (op; wordOperators) {
        auto rest = e[i + 1 .. $];
        if (rest.startsWith(op) && rest.length > op.length && rest[op.length] == ' ')
          return Condition(e[0 .. i].strip, op, rest[op.length + 1 .. $].strip);
      }
  }
  if (quoted)
    throw AplException.invalid("error.invalidCondition", expression);
  return Condition(e, "", "");
}

/// An operand: a quoted literal (without its quotes) or a template.
private string operandValue(string operand, const ExpressionContext context) {
  auto o = operand.strip;
  if (o.length >= 2 && (o[0] == '\'' || o[0] == '"') && o[$ - 1] == o[0])
    return o[1 .. $ - 1];
  return evaluateTemplate(o, context);
}

private bool numberOf(string text, out double value) {
  import std.conv : ConvException;

  auto t = text.strip;
  if (t.length == 0)
    return false;
  try {
    value = t.to!double;
    return true;
  } catch (ConvException) {
    return false;
  }
}

/// "", "false", "0", "no" are false; everything else is true.
bool truthy(string value) {
  auto v = value.strip;
  return v.length > 0 && icmp(v, "false") != 0 && v != "0" && icmp(v, "no") != 0;
}

/// Evaluate a condition against the values.
bool evaluateCondition(string expression, const ExpressionContext context = null) {
  auto c = parseCondition(expression);
  if (c.operator.length == 0)
    return truthy(operandValue(c.left, context));
  if (c.left.length == 0 || c.right.length == 0)
    throw AplException.invalid("error.invalidCondition", expression);
  auto a = operandValue(c.left, context);
  auto b = operandValue(c.right, context);
  double x, y;
  auto numeric = numberOf(a, x) && numberOf(b, y);
  switch (c.operator) {
  case "==":
    return numeric ? x == y : a == b;
  case "!=":
    return numeric ? x != y : a != b;
  case "<":
    return numeric ? x < y : a < b;
  case "<=":
    return numeric ? x <= y : a <= b;
  case ">":
    return numeric ? x > y : a > b;
  case ">=":
    return numeric ? x >= y : a >= b;
  case "contains":
    return a.canFind(b);
  case "startsWith":
    return a.startsWith(b);
  case "endsWith":
    return a.endsWith(b);
  default:
    throw AplException.invalid("error.invalidCondition", expression);
  }
}

/// Context paths of an execution.
string inputPath(string key) pure {
  return "execution.input." ~ key;
}

string stepOutputPath(string step, string key) pure {
  return "steps." ~ step ~ ".output." ~ key;
}

string stepStatusPath(string step) pure {
  return "steps." ~ step ~ ".status";
}

///
unittest {
  ExpressionContext ctx = [
    "execution.input.app": "shop", "execution.input.instances": "3", "steps.get.output.status": "200",
    "event.data.severity": "CRITICAL"
  ];
  assert(evaluateTemplate("restart $(.execution.input.app) now", ctx) == "restart shop now");
  assert(evaluateTemplate("$(.execution.input.app)-$(.steps.get.output.status)", ctx) == "shop-200");
  assert(evaluateTemplate("$(.execution.input.missing)", ctx) == "", "unknown references are empty");
  assert(evaluateTemplate("no references", ctx) == "no references");
  assert(templateReferences("a $(.x.y) b $(.z)").map!(r => r.path).array == ["x.y", "z"]);
  assert(failsWith(AplErrorKind.invalid, () { templateReferences("$(.unterminated"); }));
  assert(failsWith(AplErrorKind.invalid, () { templateReferences("$(no-dot)"); }));

  assert(evaluateCondition("$(.steps.get.output.status) == 200", ctx));
  assert(evaluateCondition("$(.execution.input.instances) > 2", ctx) && !evaluateCondition("$(.execution.input.instances) > 10", ctx));
  assert(evaluateCondition("10 > 9") && !evaluateCondition("'10' < '9'"), "numbers compare numerically");
  assert(evaluateCondition("'b' > 'a'") && evaluateCondition("'10' < 'a'"), "texts compare as texts");
  assert(evaluateCondition("$(.execution.input.app) != 'prod'", ctx));
  assert(evaluateCondition("$(.event.data.severity) contains CRIT", ctx));
  assert(evaluateCondition("$(.execution.input.app) startsWith sh", ctx));
  assert(evaluateCondition("$(.execution.input.app)", ctx) && !evaluateCondition("$(.execution.input.missing)", ctx));
  assert(!evaluateCondition("false") && !evaluateCondition("0") && evaluateCondition("yes"));
  assert(evaluateCondition("'a == b' == 'a == b'"), "operators inside quotes are literals");
  assert(parseCondition("$(.a) >= 3").operator == ">=");
  assert(failsWith(AplErrorKind.invalid, () { evaluateCondition("== 3"); }));
  assert(failsWith(AplErrorKind.invalid, () { parseCondition("'open"); }));
  assert(truthy("TRUE") && !truthy(" ") && !truthy("No"));
}
