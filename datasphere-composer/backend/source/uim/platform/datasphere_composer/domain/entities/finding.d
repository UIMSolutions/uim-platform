/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A finding of the composition check (value object). It keeps its code and
/// arguments; the message is rendered in the caller's language.
module uim.platform.datasphere_composer.domain.entities.finding;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

struct Finding {
  FindingSeverity severity;
  string code; /// catalog key "finding.<code>"
  string objectType; /// provider | product | rule | config | mapping
  string objectId;
  string[] args;

  string message(string language) const {
    return renderMessage(language, "finding." ~ code, args);
  }

  Json toRecord() const {
    auto j = Json.emptyObject;
    j["severity"] = cast(string) severity;
    j["code"] = code;
    j["objectType"] = objectType;
    j["objectId"] = objectId;
    j["args"] = textsRecord(args);
    return j;
  }

  static Finding fromRecord(Json j) {
    return Finding(domainEnumOr!FindingSeverity(textField(j, "severity"), FindingSeverity.error), textField(j, "code"),
      textField(j, "objectType"), textField(j, "objectId"), textsField(j, "args"));
  }

  Json toJson(string language) const {
    auto j = toRecord();
    j.remove("args");
    j["message"] = message(language);
    return j;
  }
}

int countOf(const Finding[] findings, FindingSeverity severity) pure {
  return cast(int) findings.count!(f => f.severity == severity);
}

///
unittest {
  auto f = Finding(FindingSeverity.error, "noProducts", "product", "", []);
  assert(Finding.fromRecord(f.toRecord) == f && f.message("de") != f.message("en"));
  assert(countOf([f, f], FindingSeverity.error) == 2 && countOf([f], FindingSeverity.warning) == 0);
}
