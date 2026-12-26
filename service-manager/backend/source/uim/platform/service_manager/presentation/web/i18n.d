/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Texts of the web console (views/i18n/<language>.properties, compiled into
/// the executable). English is the fallback for missing keys.
module uim.platform.service_manager.presentation.web.i18n;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

/// language → key → text; parsed once per thread, at the first use.
private const(string[string][string]) webTexts() {
  static string[string][string] all;
  if (all.length == 0)
    static foreach (language; supportedLanguages)
      all[language] = parseProperties(import("i18n/" ~ language ~ ".properties"));
  return all;
}

bool hasWebText(string language, string key) {
  auto texts = webTexts;
  auto found = language in texts;
  return found !is null && (key in *found) !is null;
}

/// The text of a key; {0}, {1} … are replaced by the arguments. Unknown keys are returned as they are.
string webText(string language, string key, const string[] args...) {
  if (key.length == 0)
    return "";
  auto text = hasWebText(language, key) ? webTexts[language][key]
    : hasWebText(fallbackLanguage, key) ? webTexts[fallbackLanguage][key] : key;
  return fillPlaceholders(text, args);
}

///
unittest {
  import std.regex : ctRegex, matchAll;

  assert(webText("de", "save") == "Sichern" && webText("xx", "save") == "Save" && webText("de", "no.such.key") == "no.such.key");
  assert(webText("en", "searchResults", "2", "{0}") == `2 result(s) for "{0}"`);

  // every language has every key with the same placeholders
  static string placeholders(string s) {
    return s.matchAll(ctRegex!`\{\d\}`).map!(m => m.hit).array.sort.uniq.join;
  }

  foreach (language; supportedLanguages) {
    foreach (key, text; webTexts["en"]) {
      assert(hasWebText(language, key), language ~ ": " ~ key);
      assert(webTexts[language][key].length, language ~ ": " ~ key ~ " is empty");
      assert(placeholders(webTexts[language][key]) == placeholders(text), language ~ ": placeholders of " ~ key);
    }
    foreach (key; webTexts[language].byKey)
      assert(hasWebText("en", key), language ~ ": superfluous " ~ key);
  }
}
