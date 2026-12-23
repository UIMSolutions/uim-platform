/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Limits of JSON documents: FHIR resources are kept as text and delivered as
/// they came.
module uim.platform.health_fhir.domain.types.json_text;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// Largest FHIR document of one resource.
enum size_t maxJsonBytes = 256 * 1024;
/// Deepest nesting of a JSON document (the parser is recursive).
enum size_t maxJsonDepth = 64;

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

/// The stored document (validated when it was saved); undefined if empty or unreadable.
Json jsonOrUndefined(string text) nothrow {
  if (text.length == 0)
    return Json.undefined;
  try
    return parseJsonString(text);
  catch (Exception)
    return Json.undefined;
}

///
unittest {
  assert(jsonDepth(`{"a":[{"b":"[[["}]}`) == 3 && jsonDepth(`"\"[["`) == 0);
  assert(jsonOrUndefined("{").type == Json.Type.undefined && jsonOrUndefined(`{"a":1}`).length == 1);
}
