/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Static checks of the statements (ABAP keyword documentation 7.51):
///
///   S001  a closing statement without its opening one (ENDIF without IF, …)
///   S002  a block that is not closed (IF without ENDIF, …)
///   S003  a name declared twice in the same context (DATA, TYPES, CONSTANTS,
///         FIELD-SYMBOLS, PARAMETERS)
///   S004  ELSE / ELSEIF outside of IF, WHEN outside of CASE, CATCH / CLEANUP
///         outside of TRY
///   S005  an introductory statement that does not fit the program type
///   W001  PERFORM in ABAP Objects (use methods)
///   W002  a program without its introductory statement (REPORT, PROGRAM, …)
///   W003  an unknown statement
///   I001  obsolete statements (MOVE, COMPUTE, ADD, SUBTRACT, MULTIPLY,
///         DIVIDE, TABLES, OCCURS)
///
/// Blocks: IF, CASE, DO, WHILE, LOOP, TRY, FORM, FUNCTION, MODULE, METHOD,
/// CLASS (except DEFINITION DEFERRED / LOAD), INTERFACE (except DEFERRED /
/// LOAD), SELECT (except SELECT SINGLE and SELECT … INTO TABLE / with
/// inline declarations of a table), AT (except AT SELECTION-SCREEN / AT
/// LINE-SELECTION / AT USER-COMMAND).
module uim.platform.abap_compiler.domain.services.semantic_analyser;

import core.attribute : standalone;
import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// Opening statement → closing statement.
immutable string[string] blockClosers;
/// Statements that only belong into a block → that block.
immutable string[string] innerStatements;

@standalone shared static this() @trusted {
  blockClosers = [
    "IF": "ENDIF", "CASE": "ENDCASE", "DO": "ENDDO", "WHILE": "ENDWHILE", "LOOP": "ENDLOOP", "TRY": "ENDTRY",
    "FORM": "ENDFORM", "FUNCTION": "ENDFUNCTION", "MODULE": "ENDMODULE", "METHOD": "ENDMETHOD",
    "CLASS": "ENDCLASS", "INTERFACE": "ENDINTERFACE", "SELECT": "ENDSELECT", "AT": "ENDAT"
  ];
  innerStatements = ["ELSE": "IF", "ELSEIF": "IF", "WHEN": "CASE", "CATCH": "TRY", "CLEANUP": "TRY"];
}

/// Statements that introduce a context of their own declarations.
private enum string[] declarationContexts = ["METHOD", "FORM", "FUNCTION", "MODULE"];
/// Statements that declare a name (the second token).
private enum string[] declarations = ["DATA", "TYPES", "CONSTANTS", "FIELD-SYMBOLS", "PARAMETERS", "STATICS",
    "CLASS-DATA", "SELECT-OPTIONS"];
private enum string[] obsolete = ["MOVE", "COMPUTE", "ADD", "SUBTRACT", "MULTIPLY", "DIVIDE", "TABLES"];
private enum string[] introductory = ["REPORT", "PROGRAM", "FUNCTION-POOL", "CLASS-POOL", "INTERFACE-POOL", "TYPE-POOL"];

/// Does the statement open a block?
bool opensBlock(const ParsedStatement s) {
  if ((s.keyword in blockClosers) is null)
    return false;
  auto w = s.words;
  switch (s.keyword) {
  case "CLASS":
  case "INTERFACE":
    return !(w.canFind("DEFERRED") || w.canFind("LOAD") || (w.length > 2 && w[2] == "DEFINITION" && w.canFind("DEFERRED")));
  case "SELECT":
    return !(w.canFind("SINGLE") || w.canFind("TABLE") || w.canFind("COUNT(*)"));
  case "AT":
    return !(w.length > 1 && ["SELECTION-SCREEN", "LINE-SELECTION", "USER-COMMAND", "PF"].canFind(w[1]));
  default:
    return true;
  }
}

/// Stateless analyser.
struct SemanticAnalyser {
  Diagnostic[] analyse(const ParsedStatement[] statements, ProgramType type = ProgramType.report) const {
    Diagnostic[] d;
    const(ParsedStatement)[] open;
    bool[string][] scopes = [null]; // declared names per context (global first)
    bool inClass;

    void report(DiagnosticSeverity severity, string code, const ParsedStatement s, const string[] args...) {
      d ~= Diagnostic.of(severity, code, s.line, s.tokens.length ? s.tokens[0].column : 0, args);
    }

    // introductory statement
    auto expected = introductoryStatements(type);
    if (expected.length && statements.length) {
      auto first = statements[0].keyword;
      if (introductory.canFind(first) && !expected.canFind(first))
        report(DiagnosticSeverity.error, "S005", statements[0], first, cast(string) type);
      else if (!expected.canFind(first) && type == ProgramType.report)
        report(DiagnosticSeverity.warning, "W002", statements[0], expected.join(" / "));
    }

    foreach (s; statements) {
      auto k = s.keyword;
      auto w = s.words;
      // closing statements
      bool closes;
      foreach (opener, closer; blockClosers)
        if (k == closer) {
          closes = true;
          if (open.length == 0 || open[$ - 1].keyword != opener)
            report(DiagnosticSeverity.error, "S001", s, k, opener);
          else {
            if (declarationContexts.canFind(opener) && scopes.length > 1)
              scopes = scopes[0 .. $ - 1];
            if (opener == "CLASS")
              inClass = false;
            open = open[0 .. $ - 1];
          }
          break;
        }
      if (closes)
        continue;
      // statements of a block
      if (auto block = k in innerStatements) {
        if (open.length == 0 || open[$ - 1].keyword != *block)
          report(DiagnosticSeverity.error, "S004", s, k, *block);
        continue;
      }
      if (opensBlock(s)) {
        open ~= s;
        if (declarationContexts.canFind(k))
          scopes ~= cast(bool[string]) null;
        if (k == "CLASS")
          inClass = true;
      }
      // declarations
      if (declarations.canFind(k) && w.length > 1 && !(k == "DATA" && w[1] == "BEGIN") && w[1] != "END") {
        auto name = w[1];
        auto pos = name.indexOf('(');
        if (pos > 0)
          name = name[0 .. pos];
        if (name in scopes[$ - 1])
          report(DiagnosticSeverity.error, "S003", s, s.tokens[1].value);
        else
          scopes[$ - 1][name] = true;
      }
      // style and obsolete forms
      if (k == "PERFORM" && (inClass || type == ProgramType.classPool))
        report(DiagnosticSeverity.warning, "W001", s);
      if (obsolete.canFind(k) || w.canFind("OCCURS"))
        report(DiagnosticSeverity.info, "I001", s, w.canFind("OCCURS") ? "OCCURS" : k);
      if (s.tokens.length && s.tokens[0].type == TokenType.identifier && !isStatementLike(s))
        report(DiagnosticSeverity.warning, "W003", s, s.tokens[0].value);
    }
    foreach_reverse (s; open)
      report(DiagnosticSeverity.error, "S002", s, s.keyword, blockClosers[s.keyword]);
    return d;
  }

  /// Assignments ("x = 1", "x += 1", "x ?= y"), method calls ("lo->run( )",
  /// "cl=>run( )", "run( )") and field symbols ("<fs> = …") are statements.
  private static bool isStatementLike(const ParsedStatement s) {
    if (s.tokens.length < 2)
      return false;
    auto second = s.tokens[1].value;
    return ["=", "+=", "-=", "*=", "/=", "?=", "->", "=>", "("].canFind(second)
      || s.tokens[0].value.endsWith("(") || s.tokens.any!(t => t.type == TokenType.operator && (t.value == "->" || t.value == "=>"));
  }
}

///
unittest {
  Diagnostic[] check(string src, ProgramType t = ProgramType.report) {
    AbapLexer l;
    AbapParser p;
    SemanticAnalyser a;
    return a.analyse(p.parse(l.tokenise(src).tokens).statements, t);
  }

  string[] codes(Diagnostic[] d) {
    return d.map!(x => x.code).array;
  }

  assert(check("REPORT z.\nDATA x TYPE i.\nIF x = 1.\nWRITE x.\nELSE.\nWRITE 0.\nENDIF.").length == 0);
  assert(codes(check("REPORT z.\nENDIF.")) == ["ABAP-S001"]);
  assert(codes(check("REPORT z.\nLOOP AT t INTO s.")) == ["ABAP-S002"]);
  assert(codes(check("REPORT z.\nDATA: a TYPE i, a TYPE i.")) == ["ABAP-S003"]);
  assert(codes(check("REPORT z.\nELSE.")) == ["ABAP-S004"]);
  assert(codes(check("WRITE 'x'.")) == ["ABAP-W002"]);
  assert(codes(check("REPORT z.\nMOVE 1 TO x.")) == ["ABAP-I001"]);
  assert(codes(check("REPORT z.\nfoo bar.")) == ["ABAP-W003"]);
  assert(check("REPORT z.\nx = 1.\nlo->run( ).\ncl=>run( ).").length == 0);
  assert(check("REPORT z.\nSELECT SINGLE * FROM t INTO @DATA(r).\nCLASS c DEFINITION DEFERRED.").length == 0);
  // names of a method do not clash with global ones
  assert(check("CLASS c DEFINITION.\nENDCLASS.\nCLASS c IMPLEMENTATION.\nMETHOD m.\nDATA x TYPE i.\nENDMETHOD.\nENDCLASS.\nDATA x TYPE i.", ProgramType.classPool).length == 0);
  assert(codes(check("REPORT z.", ProgramType.functionGroup)) == ["ABAP-S005"]);
  assert(codes(check("CLASS c IMPLEMENTATION.\nMETHOD m.\nPERFORM f.\nENDMETHOD.\nENDCLASS.", ProgramType.classPool)) == ["ABAP-W001"]);
}
