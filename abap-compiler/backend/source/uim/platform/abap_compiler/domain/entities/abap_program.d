/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An ABAP program of the repository (as maintained in SE38 / ADT): name,
/// type, short text, original language, package and source — plus the state
/// of its last compilation, which a change of the source resets.
module uim.platform.abap_compiler.domain.entities.abap_program;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// Largest source of a program (bytes).
enum size_t maxSourceBytes = 512 * 1024;
/// Original languages of programs (ISO codes as in SAP).
enum string[] programLanguages = ["EN", "DE"];

struct AbapProgram {
  mixin TenantEntity!AbapProgramId;

  string name; /// upper case, unique per tenant
  string title; /// short text (up to 70 characters)
  ProgramType programType = ProgramType.report;
  string language = "EN";
  string packageName = "$TMP";
  string sourceCode;
  // state of the last compilation
  CompileState compileState = CompileState.notCompiled;
  string lastJobId;
  long lastCompiledAt; /// std time
  long errors;
  long warnings;
  long compilations; /// number of compilations

  /// Lines of the source.
  size_t sourceLines() const {
    return sourceCode.length == 0 ? 0 : sourceCode.count('\n') + (sourceCode.endsWith("\n") ? 0 : 1);
  }

  /// The source changed: the last compilation no longer applies.
  void sourceChanged() {
    compileState = CompileState.notCompiled;
  }

  /// Take over the outcome of a compilation.
  void recordCompilation(string jobId, bool success, long errorCount, long warningCount, long at) {
    lastJobId = jobId;
    compileState = success ? CompileState.succeeded : CompileState.failed;
    errors = errorCount;
    warnings = warningCount;
    lastCompiledAt = at;
    compilations++;
  }

  void validate() const {
    requireProgramName(name);
    requireMaxLength(title, maxTitleLength, "title");
    if (!programLanguages.canFind(language))
      throw AbapException.invalid("error.invalidValue", "@field.language", language, programLanguages.join(", "));
    if (!isValidPackageName(packageName))
      throw AbapException.invalid("error.invalidPackage", packageName);
    if (sourceCode.length > maxSourceBytes)
      throw AbapException.invalid("error.tooLarge", "@field.sourceCode", maxSourceBytes.to!string);
  }
}

///
unittest {
  AbapProgram p;
  p.id = AbapProgramId("p1");
  p.name = "ZHELLO";
  p.sourceCode = "REPORT zhello.\nWRITE 'Hi'.\n";
  p.validate();
  assert(p.sourceLines == 2 && p.compileState == CompileState.notCompiled);
  p.recordCompilation("j1", true, 0, 1, 5);
  assert(p.compileState == CompileState.succeeded && p.compilations == 1);
  p.sourceChanged();
  assert(p.compileState == CompileState.notCompiled);
  p.language = "FR";
  assert(failsWith(AbapErrorKind.invalid, () { p.validate(); }));
}
