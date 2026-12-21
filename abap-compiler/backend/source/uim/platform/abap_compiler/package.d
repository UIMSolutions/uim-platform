/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// ABAP compiler service: an ABAP (Release 7.51 subset) compiler pipeline
/// (lexer → parser → semantic analysis → intermediate code) with a program
/// repository and compilation jobs — plus a tenant registry with onboarding,
/// plans and quotas (multi tenancy), notifications, a central search, the
/// built-in JWT login with users and roles (identity and access management)
/// and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.abap_compiler;

public {
  import uim.platform.abap_compiler.base;
  import uim.platform.abap_compiler.domain;
  import uim.platform.abap_compiler.ports;
  import uim.platform.abap_compiler.application;
  import uim.platform.abap_compiler.persistence;
  import uim.platform.abap_compiler.infrastructure;
  import uim.platform.abap_compiler.presentation;
}
