/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The languages of the service (user interfaces and user profiles).
module uim.platform.agentry.domain.services.languages;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// English is the fallback for missing texts and unknown languages.
enum string defaultLanguage = "en";

enum string[] supportedLanguages = ["en", "de", "fr", "es", "ja", "tr"];

/// The best supported language of an Accept-Language header.
string preferredLanguage(string acceptLanguage, string fallback = defaultLanguage) {
  auto best = fallback;
  double bestQuality = 0;
  foreach (part; acceptLanguage.split(",")) {
    auto fields = part.split(";");
    if (fields.length == 0) // split has no parts for an empty text
      continue;
    auto tag = fields[0].strip.toLower;
    auto code = tag.length >= 2 && (tag.length == 2 || tag[2] == '-') ? tag[0 .. 2] : "";
    double quality = 1;
    foreach (f; fields[1 .. $])
      if (f.strip.startsWith("q="))
        try
          quality = f.strip[2 .. $].to!double;
        catch (Exception)
          quality = 0;
    if (quality > bestQuality && supportedLanguages.canFind(code)) {
      best = code;
      bestQuality = quality;
    }
  }
  return best;
}

///
unittest {
  mixin(ShowTest!("languages"));

  assert(preferredLanguage("") == "en" && preferredLanguage("xx, zz;q=0.5") == "en");
  assert(preferredLanguage("de-AT,de;q=0.9,en;q=0.8") == "de");
  assert(preferredLanguage("it, tr;q=0.4, ja;q=0.7") == "ja");
  assert(preferredLanguage("fr;q=x, es;q=0.1") == "es" && preferredLanguage(",;,", "tr") == "tr");
}
