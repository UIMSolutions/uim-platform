/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Code generation: the statements of a semantically valid program as a
/// line oriented intermediate representation (IR) — the input of an
/// interpreter or byte code emitter:
///
///   <line>  <depth>  <KEYWORD>  <operands>
///
/// e.g. "0003  1  WRITE  'Hello'". Depth is the block nesting.
module uim.platform.abap_compiler.domain.services.code_generator;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

struct CodeGenerator {
  string[] generate(const ParsedStatement[] statements, string programName = "") const {
    string[] ir;
    if (programName.length)
      ir ~= "; program " ~ programName;
    size_t depth;
    foreach (s; statements) {
      if (s.tokens.length == 0)
        continue;
      auto closes = blockClosers.values.canFind(s.keyword) || (s.keyword in innerStatements) !is null;
      if (closes && depth > 0)
        depth--;
      // assignments (no leading keyword): ASSIGN with the whole statement as operands
      auto assignment = !isAbapKeyword(s.keyword);
      auto operands = s.tokens[assignment ? 0 : 1 .. $].map!(t => t.value).join(" ");
      ir ~= format("%04d  %d  %s%s", s.line, depth, assignment ? "ASSIGN" : s.keyword,
        operands.length ? "  " ~ operands : "");
      if (opensBlock(s) || (s.keyword in innerStatements) !is null)
        depth++;
    }
    ir ~= format("; %d statements", statements.length);
    return ir;
  }
}

///
unittest {
  AbapLexer l;
  AbapParser p;
  CodeGenerator g;
  auto ir = g.generate(p.parse(l.tokenise("REPORT z.\nIF 1 = 1.\nWRITE 'x'.\nELSE.\nWRITE 'y'.\nENDIF.").tokens).statements, "Z");
  assert(ir[0] == "; program Z" && ir[1] == "0001  0  REPORT  z", ir[1]);
  assert(ir[3] == "0003  1  WRITE  'x'" && ir[4] == "0004  0  ELSE" && ir[6] == "0006  0  ENDIF", ir[6]);
  auto assignment = g.generate(p.parse(l.tokenise("REPORT z.\nlv_x = 1 + 2.").tokens).statements, "Z");
  assert(assignment[2] == "0002  0  ASSIGN  lv_x = 1 + 2", assignment[2]);
}
