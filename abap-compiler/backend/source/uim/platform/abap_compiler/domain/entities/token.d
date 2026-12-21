/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A lexical unit of the ABAP source.
module uim.platform.abap_compiler.domain.entities.token;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

struct Token {
  TokenType type;
  string value; /// raw text as in the source
  size_t line; /// 1-based
  size_t column; /// 1-based

  /// Keyword or identifier text in upper case (ABAP is case insensitive).
  string upper() const {
    import std.uni : toUpper;

    return type == TokenType.keyword || type == TokenType.identifier ? value.toUpper : value;
  }

  Json toJson() const {
    auto j = Json.emptyObject;
    j["type"] = cast(string) type;
    j["value"] = value;
    j["line"] = line;
    j["column"] = column;
    return j;
  }
}
