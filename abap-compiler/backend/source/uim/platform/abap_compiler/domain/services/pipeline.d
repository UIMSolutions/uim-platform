/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The compiler pipeline: lexical analysis → syntax analysis → semantic
/// analysis → code generation (skipped for syntax checks and for sources
/// with errors). Used by the compile use case and the command line.
module uim.platform.abap_compiler.domain.services.pipeline;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

struct CompilationOutcome {
  bool success;
  Diagnostic[] diagnostics; /// sorted by line
  string[] ir;
  long tokens;
  long statements;
  long errors;
  long warnings;
  long sourceLines;
  long durationMicros;
}

struct CompilerPipeline {
  AbapLexer lexer;
  AbapParser parser;
  SemanticAnalyser analyser;
  CodeGenerator generator;

  CompilationOutcome run(string source, ProgramType type = ProgramType.report, string programName = "",
    bool checkOnly = false) const @trusted {
    auto started = MonoTime.currTime;
    CompilationOutcome o;
    auto lexed = lexer.tokenise(source);
    auto parsed = parser.parse(lexed.tokens);
    auto diagnostics = lexed.diagnostics ~ parsed.diagnostics ~ analyser.analyse(parsed.statements, type);
    diagnostics.sort!((a, b) => a.line != b.line ? a.line < b.line : a.code < b.code);
    o.diagnostics = diagnostics;
    o.tokens = lexed.tokens.count!(t => t.type != TokenType.comment && t.type != TokenType.eof);
    o.statements = parsed.statements.length;
    o.errors = countOf(diagnostics, DiagnosticSeverity.error);
    o.warnings = countOf(diagnostics, DiagnosticSeverity.warning);
    o.sourceLines = source.length == 0 ? 0 : source.count('\n') + (source.endsWith("\n") ? 0 : 1);
    o.success = o.errors == 0;
    if (o.success && !checkOnly)
      o.ir = generator.generate(parsed.statements, programName);
    o.durationMicros = (MonoTime.currTime - started).total!"usecs";
    return o;
  }
}

///
unittest {
  CompilerPipeline pipeline;
  auto ok = pipeline.run("REPORT zdemo.\nWRITE 'Hello'.\n", ProgramType.report, "ZDEMO");
  assert(ok.success && ok.statements == 2 && ok.ir.length == 4 && ok.sourceLines == 2);
  auto check = pipeline.run("REPORT zdemo.\nWRITE 'Hello'.\n", ProgramType.report, "", true);
  assert(check.success && check.ir.length == 0);
  auto bad = pipeline.run("REPORT zdemo.\nIF x = 1.\nWRITE 'open.\n");
  assert(!bad.success && bad.errors >= 2 && bad.ir.length == 0);
}
