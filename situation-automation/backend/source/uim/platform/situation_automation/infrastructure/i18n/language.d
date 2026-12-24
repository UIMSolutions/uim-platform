/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The language of the current caller (English or German).
///
/// HTTP requests: withLanguage() negotiates the Accept-Language header (the
/// SAPUI5 OData V4 model sends the UI language) or the "sap-language" query
/// parameter and keeps the result per vibe.d task, so concurrent requests
/// never see each other's language. Outside of tasks (CLI, GUI, tests) a
/// thread wide default applies (setDefaultLanguage, CLI --lang).
module uim.platform.situation_automation.infrastructure.i18n.language;

import vibe.core.task : Task, TaskLocal;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, HTTPServerRequestDelegate;
import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

private TaskLocal!string taskLanguage;
private string threadLanguage = "en";

/// The language of the caller ("en" or "de").
string currentLanguage() @trusted {
  if (Task.getThis() != Task.init) {
    auto l = taskLanguage.storage;
    if (l.length)
      return l;
  }
  return threadLanguage;
}

/// Set the language of the current task (or the thread default outside tasks).
void setCurrentLanguage(string language) @trusted {
  auto l = normalizeLanguage(language, threadLanguage);
  if (Task.getThis() != Task.init)
    taskLanguage = l;
  else
    threadLanguage = l;
}

/// The default outside of requests (CLI, GUI) and of requests without a preference.
void setDefaultLanguage(string language) {
  threadLanguage = normalizeLanguage(language, "en");
}

/// HTTP middleware: language from "sap-language" or Accept-Language; answers
/// carry Content-Language.
HTTPServerRequestDelegate withLanguage(HTTPServerRequestDelegate handler, string defaultLanguage) {
  auto fallback = normalizeLanguage(defaultLanguage, "en");
  return (HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto explicit = req.query.get("sap-language", "");
    auto l = explicit.length ? normalizeLanguage(explicit, fallback) : normalizeLanguage(req.headers.get("Accept-Language",
      ""), fallback);
    taskLanguage = l;
    res.headers["Content-Language"] = l;
    handler(req, res);
  };
}

/// The message of an exception in the caller's language.
string localizedMessage(const Exception e) @trusted {
  if (auto f = cast(const SituationAutomationException) e)
    return f.localized(currentLanguage);
  return translateFrameworkMessage(e.msg, currentLanguage);
}

/// Messages of the generic OData engine / controllers of uim.service.
string translateFrameworkMessage(string message, string language) {
  if (language != "de")
    return message;
  enum string[2][] prefixes = [
      ["Missing scope ", "Fehlende Berechtigung (Scope) "],
      ["Unknown property ", "Unbekannte Eigenschaft "],
      ["Unknown entity set ", "Unbekannte Entitätsmenge "],
      ["Unknown parameter ", "Unbekannter Parameter "],
      ["Missing parameter ", "Fehlender Parameter "],
    ];
  if (message == "A valid bearer token is required")
    return "Ein gültiges Bearer-Token ist erforderlich";
  if (message == "Internal error")
    return "Interner Fehler";
  if (message == "Request body must be a JSON object")
    return "Der Request-Body muss ein JSON-Objekt sein";
  foreach (p; prefixes)
    if (message.startsWith(p[0]))
      return p[1] ~ message[p[0].length .. $];
  if (message.endsWith(" not found"))
    return message[0 .. $ - " not found".length] ~ " wurde nicht gefunden";
  if (message.endsWith(" is not supported"))
    return message[0 .. $ - " is not supported".length] ~ " wird nicht unterstützt";
  return message;
}

///
unittest {
  setDefaultLanguage("de-DE");
  assert(currentLanguage == "de");
  setDefaultLanguage("en");
  assert(localizedMessage(SituationAutomationException.notFound("situation", "q9")) == "Situation 'q9' not found");
  setDefaultLanguage("de");
  assert(localizedMessage(SituationAutomationException.notFound("automationRule", "q9")) == "Automatisierungsregel 'q9' wurde nicht gefunden");
  assert(localizedMessage(new Exception("Missing scope 'Develop'")) == "Fehlende Berechtigung (Scope) 'Develop'");
  setDefaultLanguage("en");
  assert(translateFrameworkMessage("Missing scope 'Develop'", "en") == "Missing scope 'Develop'");
}
