/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The languages of the user interfaces and of all messages.
module uim.platform.service_manager.domain.types.languages;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

/// English is the fallback for missing texts and unknown languages.
enum string fallbackLanguage = "en";

/// English, German, French, Spanish, Japanese, Turkish.
enum string[] supportedLanguages = ["en", "de", "fr", "es", "ja", "tr"];

/// "de-AT" → "de", "ja_JP" → "ja", "" if the language is not supported.
string languageOf(string tag) {
  auto code = tag.strip.toLower;
  auto end = code.indexOfAny("-_");
  if (end >= 0)
    code = code[0 .. end];
  return supportedLanguages.canFind(code) ? code : "";
}

/// The best supported language of a tag or an Accept-Language header:
/// "it, tr;q=0.4, ja;q=0.7" → "ja"; nothing supported → fallback.
string normalizeLanguage(string header, string fallback = fallbackLanguage) {
  auto best = fallback;
  double bestQuality = 0;
  foreach (part; header.splitter(",")) {
    auto semicolon = part.indexOf(';');
    auto code = languageOf(semicolon < 0 ? part : part[0 .. semicolon]);
    if (code.length == 0)
      continue;
    double quality = 1;
    if (semicolon >= 0) {
      auto parameter = part[semicolon + 1 .. $].strip;
      if (parameter.startsWith("q="))
        try
          quality = parameter[2 .. $].strip.to!double;
        catch (ConvException)
          quality = 0;
    }
    if (quality > bestQuality) {
      best = code;
      bestQuality = quality;
    }
  }
  return best;
}

///
unittest {
  assert(normalizeLanguage("de-DE,de;q=0.9,en;q=0.8") == "de" && normalizeLanguage("fr-FR, en;q=0.5") == "fr");
  assert(normalizeLanguage("it, tr;q=0.4, ja;q=0.7") == "ja" && normalizeLanguage("fr;q=x, es;q=0.1") == "es");
  assert(normalizeLanguage("", "de") == "de" && normalizeLanguage("de_AT") == "de" && normalizeLanguage("pt") == "en");
  assert(normalizeLanguage("tr;q=0") == "en" && normalizeLanguage(",;,", "tr") == "tr" && languageOf("deu") == "");
}
