/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The condition language of business rules, evaluated against the
/// attributes of a business object:
///
///   amount > 10000 and companyCode == '1000'
///   region in ('EMEA', 'APJ') or not urgent == true
///   supplier startsWith 'SAP' and category contains 'IT'
///
///   expression := term { ("or" | "||") term }
///   term       := condition { ("and" | "&&") condition }
///   condition  := ["not" | "!"] attribute operator value
///   operator   := == | = | != | <> | < | <= | > | >= | in | contains | startsWith
///   value      := 'text' | "text" | number | true | false | ( value { , value } )   (lists after "in" only)
///
/// Numbers compare numerically when both sides are numbers, everything else
/// compares as text (case insensitive). A missing attribute is "".
module uim.platform.responsibility.domain.services.expressions;

import std.uni : icmp, toLower;
import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

enum CompareOp {
  eq,
  ne,
  lt,
  le,
  gt,
  ge,
  in_,
  contains,
  startsWith
}

struct Condition {
  string attribute;
  CompareOp op;
  string[] values;
  bool negated;

  bool matches(Json attributes) const {
    auto actual = attributeText(attributes, attribute);
    bool result;
    final switch (op) {
    case CompareOp.eq:
      result = compare(actual, values[0]) == 0;
      break;
    case CompareOp.ne:
      result = compare(actual, values[0]) != 0;
      break;
    case CompareOp.lt:
      result = ordered(actual, values[0], (int c) => c < 0);
      break;
    case CompareOp.le:
      result = ordered(actual, values[0], (int c) => c <= 0);
      break;
    case CompareOp.gt:
      result = ordered(actual, values[0], (int c) => c > 0);
      break;
    case CompareOp.ge:
      result = ordered(actual, values[0], (int c) => c >= 0);
      break;
    case CompareOp.in_:
      result = values.any!(v => compare(actual, v) == 0);
      break;
    case CompareOp.contains:
      result = actual.toLower.canFind(values[0].toLower);
      break;
    case CompareOp.startsWith:
      result = actual.toLower.startsWith(values[0].toLower);
      break;
    }
    return negated ? !result : result;
  }
}

/// A parsed condition: alternatives (or) of conjunctions (and).
struct Expression {
  Condition[][] alternatives;

  bool matches(Json attributes) const {
    foreach (conjunction; alternatives)
      if (conjunction.all!(c => c.matches(attributes)))
        return true;
    return false;
  }

  /// The attribute names the expression reads.
  string[] attributes() const {
    string[] names;
    foreach (conjunction; alternatives)
      foreach (c; conjunction)
        if (!names.canFind(c.attribute))
          names ~= c.attribute;
    return names;
  }
}

/// Parse an expression; throws invalid ("error.invalidExpression") with the position.
Expression parseExpression(string text) {
  auto p = ExpressionParser(text);
  return p.parse();
}

/// Parse and evaluate in one go (tests, simulation).
bool evaluateExpression(string text, Json attributes) {
  return parseExpression(text).matches(attributes);
}

private bool isNumber(string s, out double value) @trusted {
  auto t = s.strip;
  if (t.length == 0)
    return false;
  foreach (i, c; t)
    if (!((c >= '0' && c <= '9') || c == '.' || (i == 0 && (c == '-' || c == '+'))))
      return false;
  try {
    value = t.to!double;
    return true;
  } catch (Exception)
    return false;
}

/// Numeric comparison if both are numbers, else case insensitive text.
private int compare(string actual, string expected) {
  double a, b;
  if (isNumber(actual, a) && isNumber(expected, b))
    return a < b ? -1 : a > b ? 1 : 0;
  return icmp(actual.strip, expected.strip) < 0 ? -1 : icmp(actual.strip, expected.strip) > 0 ? 1 : 0;
}

/// Ordering comparisons with a number need a numeric attribute (missing → false).
private bool ordered(string actual, string expected, scope bool delegate(int) @safe test) {
  double a, b;
  if (isNumber(expected, b))
    return isNumber(actual, a) && test(compare(actual, expected));
  return actual.length > 0 && test(compare(actual, expected));
}

private struct ExpressionParser {
  string text;
  size_t pos;

  Expression parse() {
    skipBlanks();
    if (pos >= text.length)
      fail("expr.empty");
    Expression e;
    e.alternatives ~= parseTerm();
    while (true) {
      skipBlanks();
      if (pos >= text.length)
        break;
      if (!keyword("or") && !symbol("||"))
        fail("expr.connector");
      e.alternatives ~= parseTerm();
    }
    return e;
  }

  Condition[] parseTerm() {
    Condition[] conditions = [parseCondition()];
    while (true) {
      skipBlanks();
      auto mark = pos;
      if (keyword("and") || symbol("&&")) {
        conditions ~= parseCondition();
        continue;
      }
      pos = mark;
      break;
    }
    return conditions;
  }

  Condition parseCondition() {
    skipBlanks();
    Condition c;
    if (keyword("not") || (peek == '!' && peekAt(1) != '=' && symbol("!")))
      c.negated = true;
    skipBlanks();
    c.attribute = identifier();
    if (c.attribute.length == 0)
      fail("expr.attribute");
    skipBlanks();
    c.op = operator();
    skipBlanks();
    if (c.op == CompareOp.in_) {
      if (!symbol("("))
        fail("expr.list");
      do {
        skipBlanks();
        c.values ~= value();
        skipBlanks();
      }
      while (symbol(","));
      if (!symbol(")"))
        fail("expr.list");
    } else
      c.values = [value()];
    return c;
  }

  CompareOp operator() {
    foreach (op, s; ["==": CompareOp.eq, "!=": CompareOp.ne, "<>": CompareOp.ne, "<=": CompareOp.le,
        ">=": CompareOp.ge])
      if (symbol(op))
        return s;
    if (symbol("="))
      return CompareOp.eq;
    if (symbol("<"))
      return CompareOp.lt;
    if (symbol(">"))
      return CompareOp.gt;
    if (keyword("in"))
      return CompareOp.in_;
    if (keyword("contains"))
      return CompareOp.contains;
    if (keyword("startsWith"))
      return CompareOp.startsWith;
    fail("expr.operator");
    assert(false);
  }

  string value() {
    if (pos >= text.length)
      fail("expr.value");
    auto c = text[pos];
    if (c == '\'' || c == '"') {
      auto quote = c;
      pos++;
      string result;
      while (true) {
        if (pos >= text.length)
          fail("expr.quote");
        if (text[pos] == quote) {
          if (pos + 1 < text.length && text[pos + 1] == quote) { // doubled quote
            result ~= quote;
            pos += 2;
            continue;
          }
          pos++;
          return result;
        }
        result ~= text[pos++];
      }
    }
    auto start = pos;
    while (pos < text.length && ((text[pos] >= '0' && text[pos] <= '9') || text[pos] == '.' || ((text[pos] == '-'
        || text[pos] == '+') && pos == start)))
      pos++;
    if (pos > start) {
      double d;
      if (!isNumber(text[start .. pos], d))
        fail("expr.value", start);
      return text[start .. pos];
    }
    if (keyword("true"))
      return "true";
    if (keyword("false"))
      return "false";
    fail("expr.value");
    assert(false);
  }

  string identifier() {
    auto start = pos;
    while (pos < text.length) {
      auto c = text[pos];
      auto letter = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_';
      if (letter || (pos > start && ((c >= '0' && c <= '9') || c == '.')))
        pos++;
      else
        break;
    }
    return text[start .. pos];
  }

  /// A case insensitive keyword followed by a non-identifier character.
  bool keyword(string word) {
    skipBlanks();
    if (pos + word.length > text.length || icmp(text[pos .. pos + word.length], word) != 0)
      return false;
    auto next = pos + word.length < text.length ? text[pos + word.length] : ' ';
    auto identChar = (next >= 'a' && next <= 'z') || (next >= 'A' && next <= 'Z') || (next >= '0' && next <= '9')
      || next == '_';
    if (identChar)
      return false;
    pos += word.length;
    return true;
  }

  bool symbol(string s) {
    skipBlanks();
    if (text[pos .. $].startsWith(s)) {
      pos += s.length;
      return true;
    }
    return false;
  }

  char peek() {
    return pos < text.length ? text[pos] : '\0';
  }

  char peekAt(size_t offset) {
    return pos + offset < text.length ? text[pos + offset] : '\0';
  }

  void skipBlanks() {
    while (pos < text.length && (text[pos] == ' ' || text[pos] == '\t' || text[pos] == '\n' || text[pos] == '\r'))
      pos++;
  }

  void fail(string detail, size_t at = size_t.max) {
    throw RspException.invalid("error.invalidExpression", ((at == size_t.max ? pos : at) + 1).to!string, "@" ~ detail);
  }
}

///
unittest {
  auto po = Json(["amount": Json(25_000), "companyCode": Json("1000"), "region": Json("EMEA"), "urgent": Json(true),
      "supplier": Json("SAP SE")]);
  assert(evaluateExpression("amount > 10000 and companyCode == '1000'", po));
  assert(!evaluateExpression("amount > 30000", po) && evaluateExpression("amount >= 25000 && amount <= 25000", po));
  assert(evaluateExpression("amount > 30000 or region in ('emea', 'APJ')", po));
  assert(evaluateExpression("not urgent == false", po) && evaluateExpression("!urgent = false", po));
  assert(evaluateExpression("supplier startsWith 'sap' and supplier contains \"se\"", po));
  assert(evaluateExpression("companyCode <> '2000'", po) && !evaluateExpression("missing > 1", po));
  assert(evaluateExpression("missing == ''", po) && evaluateExpression("name == 'O''Brien'", Json(["name": Json("O'Brien")])));
  assert(parseExpression("a == 1 or b == 2 and c == 3").alternatives.length == 2);
  assert(parseExpression("a == 1 and b in (1, 2)").attributes == ["a", "b"]);
  foreach (bad; ["", "amount", "amount >", "amount > 'x", "a == 1 b == 2", "a in 1", "a in (1, 2", "== 1", "a ~ 1"])
    assert(failsWith(RspErrorKind.invalid, () { parseExpression(bad); }), bad);
  try
    parseExpression("amount >");
  catch (ResponsibilityException e)
    assert(e.msg == "The expression is invalid at position 9: a quoted text, a number, true or false is expected", e.msg);
}
