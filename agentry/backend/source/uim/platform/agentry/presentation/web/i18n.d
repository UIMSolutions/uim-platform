/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Texts of the web console: views/i18n/<language>.properties, embedded in
/// the executable. English is the fallback for missing keys.
module uim.platform.agentry.presentation.web.i18n;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// key=value lines; empty lines and lines starting with # are skipped.
string[string] parseProperties(string content) {
  string[string] texts;
  foreach (line; content.split("\n")) {
    auto eq = line.indexOf('=');
    if (eq > 0 && line[0] != '#')
      texts[line[0 .. eq].strip] = line[eq + 1 .. $].strip;
  }
  return texts;
}

private string[string][string] loadCatalogs() {
  string[string][string] all;
  static foreach (language; supportedLanguages)
    all[language] = parseProperties(import("i18n/" ~ language ~ ".properties"));
  return all;
}

private string[string][string] catalogs; // one copy per thread, filled at first use

bool hasWebText(string language, string key) {
  if (catalogs is null)
    catalogs = loadCatalogs();
  auto texts = language in catalogs;
  return texts !is null && (key in *texts) !is null;
}

/// The text of a key; {0}, {1} … are replaced by the arguments. Unknown keys are returned as they are.
string webText(string language, string key, const string[] args...) {
  if (key.length == 0)
    return "";
  auto text = hasWebText(language, key) ? catalogs[language][key]
    : hasWebText(defaultLanguage, key) ? catalogs[defaultLanguage][key] : key;
  if (args.length == 0)
    return text;
  // one pass: placeholders inside of arguments are data
  string result;
  for (size_t i = 0; i < text.length; i++) {
    if (i + 2 < text.length && text[i] == '{' && text[i + 2] == '}' && text[i + 1] >= '0' && text[i + 1] - '0' < args.length) {
      result ~= args[text[i + 1] - '0'];
      i += 2;
    } else
      result ~= text[i];
  }
  return result;
}

///
unittest {
  import std.regex : ctRegex, matchAll;

  mixin(ShowTest!("web texts"));

  assert(webText("de", "save") == "Sichern" && webText("xx", "save") == "Save" && webText("de", "no.such.key") == "no.such.key");
  assert(webText("en", "searchResults", "2", "{0}") == `2 result(s) for "{0}"`);

  // every language has every key with the same placeholders
  static string placeholders(string s) {
    return s.matchAll(ctRegex!`\{\d\}`).map!(m => m.hit).array.sort.uniq.join;
  }

  foreach (language; supportedLanguages) {
    foreach (key, text; catalogs["en"]) {
      assert(hasWebText(language, key), language ~ ": " ~ key);
      assert(catalogs[language][key].length, language ~ ": " ~ key ~ " is empty");
      assert(placeholders(catalogs[language][key]) == placeholders(text), language ~ ": placeholders of " ~ key);
    }
    foreach (key; catalogs[language].byKey)
      assert(hasWebText("en", key), language ~ ": superfluous " ~ key);
  }
}
