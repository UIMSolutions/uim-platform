/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Syntax analysis: splits the token stream into statements (terminated by
/// "."), expands chained statements ("DATA: a TYPE i, b TYPE string." →
/// "DATA a TYPE i." and "DATA b TYPE string.") and reports statements
/// without a period (ABAP-P001) and empty chains (ABAP-P002).
module uim.platform.abap_compiler.domain.services.parser;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// A statement (a simplified AST node): its keyword and its tokens.
struct ParsedStatement {
  string keyword; /// first token in upper case ("DATA", "IF", "LV_X" for assignments)
  Token[] tokens; /// without the period
  size_t line; /// line of the first token
  bool chained; /// part of a chained statement

  /// Token texts in upper case (keywords, names).
  string[] words() const {
    return tokens.map!(t => t.upper).array;
  }

  /// The source form ("DATA lv_x TYPE i").
  string text() const {
    return tokens.map!(t => t.value).join(" ");
  }

  bool has(string word) const {
    return words.canFind(word);
  }

  Json toJson() const {
    auto j = Json.emptyObject;
    j["keyword"] = keyword;
    j["text"] = text;
    j["line"] = line;
    return j;
  }
}

struct ParseResult {
  ParsedStatement[] statements;
  Diagnostic[] diagnostics;
}

/// Stateless parser.
struct AbapParser {
  ParseResult parse(const Token[] tokens) const {
    ParseResult r;
    Token[] current;

    void emit(Token[] part, bool chained) {
      if (part.length == 0)
        return;
      r.statements ~= ParsedStatement(part[0].upper, part.dup, part[0].line, chained);
    }

    void finish() {
      auto colon = current.countUntil!(t => t.type == TokenType.colon);
      if (colon < 0)
        emit(current, false);
      else {
        auto prefix = current[0 .. colon];
        auto rest = current[colon + 1 .. $];
        if (rest.length == 0)
          r.diagnostics ~= Diagnostic.of(DiagnosticSeverity.error, "P002", current[colon].line, current[colon].column);
        // split at the commas of the chain (not inside parentheses)
        Token[] part;
        int depth;
        foreach (t; rest) {
          if (t.type == TokenType.lparen)
            depth++;
          else if (t.type == TokenType.rparen && depth > 0)
            depth--;
          if (t.type == TokenType.comma && depth == 0) {
            emit(prefix ~ part, true);
            part = null;
          } else
            part ~= t;
        }
        emit(prefix ~ part, true);
      }
      current = null;
    }

    foreach (t; tokens) {
      final switch (t.type) {
      case TokenType.comment:
        break;
      case TokenType.eof:
        if (current.length) {
          r.diagnostics ~= Diagnostic.of(DiagnosticSeverity.error, "P001", current[$ - 1].line, current[$ - 1].column,
            current[0].value);
          finish();
        }
        break;
      case TokenType.period:
        finish();
        break;
      case TokenType.keyword:
      case TokenType.identifier:
      case TokenType.integer:
      case TokenType.text:
      case TokenType.operator:
      case TokenType.comma:
      case TokenType.colon:
      case TokenType.lparen:
      case TokenType.rparen:
        current ~= t;
      }
    }
    return r;
  }
}

///
unittest {
  AbapLexer lexer;
  AbapParser parser;
  auto r = parser.parse(lexer.tokenise("REPORT z.\nDATA: a TYPE i, b TYPE string.\nWRITE: / a, b.").tokens);
  assert(r.diagnostics.length == 0);
  assert(r.statements.map!(s => s.keyword).array == ["REPORT", "DATA", "DATA", "WRITE", "WRITE"]);
  assert(r.statements[2].text == "DATA b TYPE string" && r.statements[2].chained);
  auto open = parser.parse(lexer.tokenise("WRITE 'x'").tokens);
  assert(open.diagnostics[0].code == "ABAP-P001" && open.statements.length == 1);
  auto call = parser.parse(lexer.tokenise("cl_demo=>show( VALUE #( ( 1 ) , ( 2 ) ) ).").tokens);
  assert(call.statements.length == 1);
}
