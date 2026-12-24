/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// JSON documents (deployment and extension descriptors) are kept as text: validated on the way in, delivered unchanged.
module uim.platform.solution_lifecycle.domain.types.json_text;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// Largest JSON document of one attribute.
enum size_t maxJsonBytes = 256 * 1024;
/// Deepest nesting of a JSON document (the parser is recursive).
enum size_t maxJsonDepth = 64;

/// The kind of document an attribute holds.
enum JsonKind {
  object,
  array,
  any /// object or array
}

/// The nesting depth of a JSON text (brackets outside of strings).
size_t jsonDepth(string text) pure nothrow @nogc {
  size_t depth, deepest;
  bool quoted, escaped;
  foreach (char c; text) {
    if (escaped)
      escaped = false;
    else if (quoted) {
      if (c == '\\')
        escaped = true;
      else if (c == '"')
        quoted = false;
    } else if (c == '"')
      quoted = true;
    else if (c == '{' || c == '[') {
      depth++;
      if (depth > deepest)
        deepest = depth;
    } else if ((c == '}' || c == ']') && depth > 0)
      depth--;
  }
  return deepest;
}

/// The document, or Json.undefined for ""; throws invalid if it is not JSON
/// of the kind.
Json requireJson(string text, JsonKind kind, string field) {
  if (text.strip.length == 0)
    return Json.undefined;
  if (text.length > maxJsonBytes)
    throw SolutionLifecycleException.invalid("error.tooLarge", "@field." ~ field, maxJsonBytes.to!string);
  if (jsonDepth(text) > maxJsonDepth)
    throw SolutionLifecycleException.invalid("error.jsonDepth", "@field." ~ field, maxJsonDepth.to!string);
  Json j;
  try
    j = parseJsonString(text);
  catch (Exception)
    throw SolutionLifecycleException.invalid("error.invalidJson", "@field." ~ field);
  auto isArray = j.type == Json.Type.array;
  if (kind == JsonKind.object && !j.isObject)
    throw SolutionLifecycleException.invalid("error.jsonObject", "@field." ~ field);
  if (kind == JsonKind.array && !isArray)
    throw SolutionLifecycleException.invalid("error.jsonArray", "@field." ~ field);
  if (kind == JsonKind.any && !isArray && !j.isObject)
    throw SolutionLifecycleException.invalid("error.invalidJson", "@field." ~ field);
  return j;
}

/// The stored document (validated when it was saved); undefined if empty or unreadable.
Json jsonOrUndefined(string text) nothrow {
  if (text.length == 0)
    return Json.undefined;
  try
    return parseJsonString(text);
  catch (Exception)
    return Json.undefined;
}

/// A text member of an object ("" if missing or not a text).
string memberText(Json j, string key) @trusted {
  return j.type == Json.Type.object && key in j && j[key].type == Json.Type.string ? j[key].get!string : "";
}

/// The texts of an array member.
string[] memberTexts(Json j, string key) @trusted {
  string[] values;
  if (j.type == Json.Type.object && key in j && j[key].type == Json.Type.array)
    foreach (v; j[key].get!(Json[]))
      if (v.type == Json.Type.string)
        values ~= v.get!string;
  return values;
}

/// Number of entries of an array or object text (0 for "").
size_t jsonCount(string text) {
  auto j = jsonOrUndefined(text);
  return j.type == Json.Type.array || j.isObject ? j.length : 0;
}

///
unittest {
  assert(jsonDepth(`{"a":[{"b":"[[["}]}`) == 3 && jsonDepth(`"\"[["`) == 0);
  assert(requireJson("", JsonKind.object, "descriptor").type == Json.Type.undefined);
  assert(requireJson(`[1,2]`, JsonKind.array, "value").length == 2 && jsonCount(`{"a":1}`) == 1 && jsonCount("") == 0);
  foreach (bad; [`{`, `[1]`, `"x"`])
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () { requireJson(bad, JsonKind.object, "descriptor"); }), bad);
  assert(failsWith(SolutionLifecycleErrorKind.invalid, () {
      requireJson("[".replicate(100) ~ "]".replicate(100), JsonKind.array, "value");
    }));
  auto o = parseJsonString(`{"a":"x","b":["y",1]}`);
  assert(memberText(o, "a") == "x" && memberText(o, "b") == "" && memberTexts(o, "b") == ["y"]);
}
