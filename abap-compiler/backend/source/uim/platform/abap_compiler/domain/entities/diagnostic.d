/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A compiler diagnostic (error, warning, info) of a source position. The
/// message is stored as a catalog key with arguments (encodeMessage) and
/// rendered in the reader's language.
module uim.platform.abap_compiler.domain.entities.diagnostic;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

struct Diagnostic {
  DiagnosticSeverity severity = DiagnosticSeverity.error;
  string code; /// "ABAP-S001"
  string message; /// encoded catalog message (key + arguments)
  size_t line; /// 1-based, 0 = unknown
  size_t column; /// 1-based, 0 = unknown

  /// A diagnostic with the catalog message "diag.<code>".
  static Diagnostic of(DiagnosticSeverity severity, string code, size_t line, size_t column, const string[] args...) {
    return Diagnostic(severity, "ABAP-" ~ code, encodeMessage("diag." ~ code, args), line, column);
  }

  bool isError() const {
    return severity == DiagnosticSeverity.error;
  }

  /// The message in a language.
  string text(string language = "en") const {
    return decodeMessage(language, message);
  }

  Json toJson(string language = "en") const {
    auto j = Json.emptyObject;
    j["severity"] = cast(string) severity;
    j["code"] = code;
    j["message"] = text(language);
    j["line"] = line;
    j["column"] = column;
    return j;
  }

  /// Storage form (the encoded message, not the rendered text).
  Json toRecord() const {
    auto j = toJson();
    j["message"] = message;
    return j;
  }

  static Diagnostic fromRecord(Json j) @trusted {
    Diagnostic d;
    if (!j.isObject)
      return d;
    d.severity = domainEnumOr!DiagnosticSeverity(j["severity"].opt!string(""), DiagnosticSeverity.error);
    d.code = j["code"].opt!string("");
    d.message = j["message"].opt!string("");
    d.line = cast(size_t) j["line"].opt!long(0);
    d.column = cast(size_t) j["column"].opt!long(0);
    return d;
  }
}

/// Number of diagnostics of a severity.
size_t countOf(const Diagnostic[] diagnostics, DiagnosticSeverity severity) {
  return diagnostics.count!(d => d.severity == severity);
}

///
unittest {
  auto d = Diagnostic.of(DiagnosticSeverity.error, "S001", 3, 1, "ENDIF", "IF");
  assert(d.code == "ABAP-S001" && d.isError && d.text("en").canFind("ENDIF"));
  auto back = Diagnostic.fromRecord(d.toRecord);
  assert(back == d && countOf([d, back], DiagnosticSeverity.error) == 2);
}
