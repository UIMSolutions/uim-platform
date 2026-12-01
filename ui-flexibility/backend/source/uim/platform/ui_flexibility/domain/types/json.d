/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// JSON content of changes, variants and personalizations. The content is
/// stored as canonical JSON text (an object), so every storage keeps it
/// verbatim and its size can be limited.
module uim.platform.ui_flexibility.domain.types.json;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

/// Default limit of a content (256 KiB; see the policy).
enum size_t defaultMaxContentBytes = 256 * 1024;

/// Parse and re-serialize a JSON object ("" → "{}"); throws invalid.
string canonicalJsonObject(string text, string field, size_t maxBytes = defaultMaxContentBytes) @trusted {
  auto t = text.strip;
  if (t.length == 0)
    return "{}";
  if (t.length > maxBytes)
    throw FlxException.invalid("error.contentTooLarge", "@field." ~ field, maxBytes.to!string);
  Json j;
  try
    j = parseJsonString(t);
  catch (Exception e)
    throw FlxException.invalid("error.invalidJson", "@field." ~ field);
  if (!j.isObject)
    throw FlxException.invalid("error.jsonObject", "@field." ~ field);
  return j.toString;
}

/// The JSON object of a stored content text (Json.emptyObject if broken).
Json contentJson(string text) @trusted {
  if (text.strip.length == 0)
    return Json.emptyObject;
  try {
    auto j = parseJsonString(text);
    return j.isObject ? j : Json.emptyObject;
  } catch (Exception)
    return Json.emptyObject;
}

///
unittest {
  assert(canonicalJsonObject(" { \"a\" : 1 } ", "content") == `{"a":1}`);
  assert(canonicalJsonObject("", "content") == "{}");
  assert(failsWith(FlxErrorKind.invalid, () { canonicalJsonObject("[1]", "content"); }));
  assert(failsWith(FlxErrorKind.invalid, () { canonicalJsonObject("{x", "content"); }));
  assert(failsWith(FlxErrorKind.invalid, () { canonicalJsonObject(`{"a":"long"}`, "content", 5); }));
  assert(contentJson("broken").length == 0 && contentJson(`{"b":true}`)["b"].get!bool);
}
