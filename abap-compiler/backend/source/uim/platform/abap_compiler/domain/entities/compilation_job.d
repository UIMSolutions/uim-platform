/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// One run of the compiler: a program of the repository or ad-hoc source,
/// its outcome (diagnostics, intermediate code) and timing.
module uim.platform.abap_compiler.domain.entities.compilation_job;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// Largest intermediate code kept with a job (lines).
enum size_t maxStoredIrLines = 5000;

struct CompilationJob {
  mixin TenantEntity!CompilationJobId;

  AbapProgramId programId; /// "" for ad-hoc source
  string programName;
  ProgramType programType = ProgramType.report;
  CompilationStatus status = CompilationStatus.pending;
  bool checkOnly; /// syntax check without code generation
  string sourceCode; /// the compiled source (ad-hoc jobs only)
  Diagnostic[] diagnostics;
  string[] generatedCode;
  long tokens;
  long statements;
  long errors;
  long warnings;
  long sourceLines;
  long startedAt; /// std time
  long finishedAt;
  long durationMicros;

  bool succeeded() const {
    return status == CompilationStatus.succeeded;
  }

  bool isAdHoc() const {
    return programId.isNull;
  }

  /// Take over the outcome of the pipeline.
  void complete(const CompilationOutcome o, long finished) {
    status = o.success ? CompilationStatus.succeeded : CompilationStatus.failed;
    diagnostics = o.diagnostics.dup;
    generatedCode = o.ir.length > maxStoredIrLines ? o.ir[0 .. maxStoredIrLines].dup : o.ir.dup;
    tokens = o.tokens;
    statements = o.statements;
    errors = o.errors;
    warnings = o.warnings;
    sourceLines = o.sourceLines;
    finishedAt = finished;
    durationMicros = o.durationMicros;
  }
}

///
unittest {
  CompilationJob j;
  assert(j.isAdHoc && !j.succeeded);
  CompilationOutcome o;
  o.success = true;
  o.ir = ["WRITE 'x'"];
  j.complete(o, 10);
  assert(j.succeeded && j.generatedCode.length == 1 && j.finishedAt == 10);
}
