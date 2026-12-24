/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// JSON documents of the design model (component trees, fields, nodes, themes …)
/// are kept as text: validated on the way in, delivered unchanged.
module uim.platform.situation_automation.domain.types.json_text;

import uim.platform.situation_automation;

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
    throw SituationAutomationException.invalid("error.tooLarge", "@field." ~ field, maxJsonBytes.to!string);
  if (jsonDepth(text) > maxJsonDepth)
    throw SituationAutomationException.invalid("error.jsonDepth", "@field." ~ field, maxJsonDepth.to!string);
  Json j;
  try
    j = parseJsonString(text);
  catch (Exception)
    throw SituationAutomationException.invalid("error.invalidJson", "@field." ~ field);
  auto isArray = j.type == Json.Type.array;
  if (kind == JsonKind.object && !j.isObject)
    throw SituationAutomationException.invalid("error.jsonObject", "@field." ~ field);
  if (kind == JsonKind.array && !isArray)
    throw SituationAutomationException.invalid("error.jsonArray", "@field." ~ field);
  if (kind == JsonKind.any && !isArray && !j.isObject)
    throw SituationAutomationException.invalid("error.invalidJson", "@field." ~ field);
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

/// Number of entries of an array or object text (0 for "").
size_t jsonCount(string text) {
  auto j = jsonOrUndefined(text);
  return j.type == Json.Type.array || j.isObject ? j.length : 0;
}

/// Every text value of a member, anywhere in a document
/// (e.g. "component" in a component tree), without duplicates.
string[] textsNamed(Json document, string member) @trusted {
  string[] found;
  void walk(Json j) {
    if (j.type == Json.Type.array) {
      foreach (item; j.get!(Json[]))
        walk(item);
    } else if (j.type == Json.Type.object)
      foreach (string key, value; j) {
        if (key == member && value.type == Json.Type.string) {
          auto text = value.get!string.strip;
          if (text.length && !found.canFind(text))
            found ~= text;
        } else
          walk(value);
      }
  }

  walk(document);
  return found;
}

///
unittest {
  assert(jsonDepth(`{"a":[{"b":"[[["}]}`) == 3 && jsonDepth(`"\"[["`) == 0);
  assert(requireJson("", JsonKind.object, "layoutConfig").type == Json.Type.undefined);
  assert(requireJson(`[1,2]`, JsonKind.array, "fields").length == 2 && jsonCount(`{"a":1}`) == 1 && jsonCount("") == 0);
  foreach (bad; [`{`, `[1]`, `"x"`])
    assert(failsWith(SituationAutomationErrorKind.invalid, () { requireJson(bad, JsonKind.object, "layoutConfig"); }), bad);
  assert(failsWith(SituationAutomationErrorKind.invalid, () {
      requireJson("[".replicate(100) ~ "]".replicate(100), JsonKind.array, "nodes");
    }));
  auto tree = parseJsonString(`[{"component":"card","children":[{"component":"text"},{"component":"card"}]}]`);
  assert(textsNamed(tree, "component").sort.array == ["card", "text"]);
}
