/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive).
module uim.platform.abap_compiler.domain.enumerations.abap;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// Program type (program attribute TYPE of the ABAP repository).
enum ProgramType : string {
  report = "report", /// executable program (1)
  include = "include", /// include program (I)
  modulePool = "modulePool", /// module pool / dialog program (M)
  functionGroup = "functionGroup", /// function group (F)
  classPool = "classPool", /// class pool (K)
  interfacePool = "interfacePool", /// interface pool (J)
  subroutinePool = "subroutinePool", /// subroutine pool (S)
  typePool = "typePool" /// type group (T)
}

/// The statements that may introduce a program of a type.
string[] introductoryStatements(ProgramType t) pure {
  final switch (t) {
  case ProgramType.report:
    return ["REPORT", "PROGRAM"];
  case ProgramType.include:
    return null; // includes have no introductory statement
  case ProgramType.modulePool:
  case ProgramType.subroutinePool:
    return ["PROGRAM"];
  case ProgramType.functionGroup:
    return ["FUNCTION-POOL"];
  case ProgramType.classPool:
    return ["CLASS-POOL", "CLASS"];
  case ProgramType.interfacePool:
    return ["INTERFACE-POOL", "INTERFACE"];
  case ProgramType.typePool:
    return ["TYPE-POOL"];
  }
}

/// Lifecycle of a compilation job.
enum CompilationStatus : string {
  pending = "pending",
  running = "running",
  succeeded = "succeeded",
  failed = "failed"
}

/// The compile state of a program: its last compilation, or notCompiled
/// if the source changed since.
enum CompileState : string {
  notCompiled = "notCompiled",
  succeeded = "succeeded",
  failed = "failed"
}

enum DiagnosticSeverity : string {
  error = "error",
  warning = "warning",
  info = "info"
}

/// Lexical category of a token.
enum TokenType : string {
  keyword = "keyword",
  identifier = "identifier",
  integer = "integer",
  text = "text", /// 'text field literal', `string literal`, |string template|
  operator = "operator",
  comment = "comment",
  period = "period", /// statement terminator
  comma = "comma",
  colon = "colon", /// chain colon
  lparen = "lparen",
  rparen = "rparen",
  eof = "eof"
}

/// Subscription plan of a tenant (default quotas).
enum TenantPlan : string {
  free = "free",
  standard = "standard",
  enterprise = "enterprise"
}

/// A suspended tenant cannot log in or call the service.
enum TenantStatus : string {
  active = "active",
  suspended = "suspended"
}

/// Urgency of a notification of the header.
enum NotificationPriority : string {
  low = "low",
  medium = "medium",
  high = "high"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens
  administration = "administration", /// users, roles, tenants, log purge
  development = "development", /// programs
  operation = "operation", /// compilations
  system = "system" /// start, demo content, housekeeping
}

///
unittest {
  assert(introductoryStatements(ProgramType.report) == ["REPORT", "PROGRAM"]);
  assert(introductoryStatements(ProgramType.include).length == 0);
  assert(cast(string) ProgramType.classPool == "classPool");
}
