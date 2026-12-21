/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Lexical analysis of ABAP source (Release 7.51 rules, see
/// https://help.sap.com/doc/abapdocu_751_index_htm/7.51/en-US/abenabap_overview.htm):
///
///   comments        "*" in column 1 (whole line), '"' up to the end of line
///   literals        'text field' and `string` (a doubled delimiter escapes
///                   it), |string templates|, integers
///   names           letters, digits, "_", "/" (namespaces) and "-"
///                   (component selector, CLASS-DATA); "->" and "=>" end a name
///   operators       = <> < > <= >= + - * / ** && -> => ?= += -= *= /= @ ~
///   punctuation     . , : ( )
///
/// Unterminated literals are reported as errors (ABAP-L001).
module uim.platform.abap_compiler.domain.services.lexer;

import core.attribute : standalone;
import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// Keywords recognised by the lexer (core subset of ABAP 7.51).
immutable string[] abapKeywords = [
  "ABAP", "ADD", "ALIASES", "AND", "APPEND", "ASSIGN", "AT", "AUTHORITY-CHECK", "BEGIN", "BETWEEN", "BY", "CALL",
  "CASE", "CATCH", "CHECK", "CLASS", "CLASS-DATA", "CLASS-METHODS", "CLASS-POOL", "CLEANUP", "CLEAR", "CLOSE",
  "COLLECT", "COMMIT", "COMPUTE", "CONCATENATE", "CONDENSE", "CONSTANTS", "CONTINUE", "CREATE", "DATA",
  "DEFINE", "DEFINITION", "DELETE", "DESCRIBE", "DIVIDE", "DO", "ELSE", "ELSEIF", "END-OF-DEFINITION",
  "END-OF-SELECTION", "ENDAT", "ENDCASE", "ENDCLASS", "ENDDO", "ENDFORM", "ENDFUNCTION", "ENDIF", "ENDINTERFACE",
  "ENDLOOP", "ENDMETHOD", "ENDMODULE", "ENDSELECT", "ENDTRY", "ENDWHILE", "EVENTS", "EXIT", "EXPORT",
  "EXPORTING", "FIELD-SYMBOLS", "FIND", "FORM", "FREE", "FROM", "FUNCTION", "FUNCTION-POOL", "GET", "IF",
  "IMPLEMENTATION", "IMPORT", "IMPORTING", "IN", "INCLUDE", "INITIALIZATION", "INSERT", "INTERFACE",
  "INTERFACE-POOL", "INTERFACES", "INTO", "IS", "LEAVE", "LIKE", "LOOP", "METHOD", "METHODS", "MODIFY",
  "MODULE", "MOVE", "MULTIPLY", "NEW", "NOT", "OCCURS", "OR", "PARAMETERS", "PERFORM", "PRIVATE", "PROGRAM",
  "PROTECTED", "PUBLIC", "RAISE", "RAISING", "READ", "RECEIVE", "REFRESH", "REPLACE", "REPORT", "RETURN",
  "RETURNING", "ROLLBACK", "SECTION", "SELECT", "SELECT-OPTIONS", "SET", "SINGLE", "SORT", "SPLIT",
  "START-OF-SELECTION", "STATICS", "SUBMIT", "SUBTRACT", "TABLE", "TABLES", "TRANSLATE", "TRY", "TYPE",
  "TYPE-POOL", "TYPE-POOLS", "TYPES", "UPDATE", "VALUE", "WHEN", "WHERE", "WHILE", "WITH", "WRITE"
];

private immutable bool[string] keywordSet;

@standalone shared static this() @trusted {
  bool[string] set;
  foreach (k; abapKeywords)
    set[k] = true;
  keywordSet = cast(immutable) set;
}

bool isAbapKeyword(string word) @trusted {
  import std.uni : toUpper;

  return (word.toUpper in keywordSet) !is null;
}

struct LexResult {
  Token[] tokens; /// ends with an eof token
  Diagnostic[] diagnostics;
}

private enum string[] twoCharOperators = ["<=", ">=", "<>", "**", "&&", "->", "=>", "?=", "+=", "-=", "*=", "/="];

private bool isNameStart(char c) pure {
  return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || c == '_' || c == '/';
}

private bool isNamePart(char c) pure {
  return isNameStart(c) || (c >= '0' && c <= '9') || c == '-';
}

/// Stateless lexer.
struct AbapLexer {
  LexResult tokenise(string source) const {
    LexResult r;
    size_t pos, line = 1, col = 1;

    void advance(size_t n = 1) {
      foreach (_; 0 .. n)
        if (pos < source.length) {
          if (source[pos] == '\n') {
            line++;
            col = 1;
          } else
            col++;
          pos++;
        }
    }

    char at(size_t ahead = 0) {
      return pos + ahead < source.length ? source[pos + ahead] : '\0';
    }

    void add(TokenType type, size_t start, size_t tokLine, size_t tokCol) {
      auto text = source[start .. pos];
      r.tokens ~= Token(type == TokenType.identifier && isAbapKeyword(text) ? TokenType.keyword : type, text,
        tokLine, tokCol);
    }

    while (pos < source.length) {
      auto c = at();
      auto tokLine = line, tokCol = col, start = pos;
      if (c == ' ' || c == '\t' || c == '\r' || c == '\n') {
        advance();
        continue;
      }
      if ((c == '*' && col == 1) || c == '"') { // comments
        while (pos < source.length && at() != '\n')
          advance();
        add(TokenType.comment, start, tokLine, tokCol);
        continue;
      }
      if (c == '\'' || c == '`' || c == '|') { // literals and string templates
        advance();
        bool closed;
        while (pos < source.length && at() != '\n') {
          if (at() == c) {
            if (c != '|' && at(1) == c) { // doubled delimiter
              advance(2);
              continue;
            }
            advance();
            closed = true;
            break;
          }
          if (c == '|' && at() == '\\') // escapes in templates
            advance();
          advance();
        }
        if (!closed)
          r.diagnostics ~= Diagnostic.of(DiagnosticSeverity.error, "L001", tokLine, tokCol, [c].idup);
        add(TokenType.text, start, tokLine, tokCol);
        continue;
      }
      if (c >= '0' && c <= '9') {
        while (at() >= '0' && at() <= '9')
          advance();
        add(TokenType.integer, start, tokLine, tokCol);
        continue;
      }
      if (isNameStart(c)) {
        while (isNamePart(at()) && !(at() == '-' && at(1) == '>'))
          advance();
        add(TokenType.identifier, start, tokLine, tokCol);
        continue;
      }
      switch (c) {
      case '.':
        advance();
        add(TokenType.period, start, tokLine, tokCol);
        break;
      case ',':
        advance();
        add(TokenType.comma, start, tokLine, tokCol);
        break;
      case ':':
        advance();
        add(TokenType.colon, start, tokLine, tokCol);
        break;
      case '(':
        advance();
        add(TokenType.lparen, start, tokLine, tokCol);
        break;
      case ')':
        advance();
        add(TokenType.rparen, start, tokLine, tokCol);
        break;
      default:
        auto two = pos + 1 < source.length ? source[pos .. pos + 2] : "";
        advance(twoCharOperators.canFind(two) ? 2 : 1);
        add(TokenType.operator, start, tokLine, tokCol);
      }
    }
    r.tokens ~= Token(TokenType.eof, "", line, col);
    return r;
  }
}

///
unittest {
  AbapLexer lexer;
  auto r = lexer.tokenise("* comment\nDATA lv_text TYPE string VALUE 'It''s'. \" note\nlo_obj->run( ).");
  auto types = r.tokens.map!(t => t.type).array;
  assert(r.diagnostics.length == 0);
  assert(types[0] == TokenType.comment && types[1] == TokenType.keyword && r.tokens[1].value == "DATA");
  assert(r.tokens.canFind!(t => t.value == "'It''s'" && t.type == TokenType.text));
  assert(r.tokens.canFind!(t => t.value == "lo_obj" && t.type == TokenType.identifier));
  assert(r.tokens.canFind!(t => t.value == "->" && t.type == TokenType.operator));
  assert(r.tokens[$ - 1].type == TokenType.eof);
  assert(lexer.tokenise("WRITE 'open.").diagnostics[0].code == "ABAP-L001");
  assert(lexer.tokenise("CLASS-DATA x TYPE i.").tokens[0].value == "CLASS-DATA");
  assert(lexer.tokenise("x = |Hello { name }|.").tokens[2].type == TokenType.text);
}
