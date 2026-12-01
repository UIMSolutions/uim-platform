/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// UI Flexibility service (SAP UI5 flexibility services style): registered
/// SAPUI5 applications, key user adaptations (changes) in layers, view
/// variants, drafts and versions with activation, end-user personalization,
/// the effective flex data of an app, the built-in JWT login with users and
/// roles and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.ui_flexibility;

public {
  import uim.service;
  import uim.service.presentation.odata;
  import uim.service.presentation.cli;
  import uim.platform.ui_flexibility.domain;
  import uim.platform.ui_flexibility.ports;
  import uim.platform.ui_flexibility.application;
  import uim.platform.ui_flexibility.persistence;
  import uim.platform.ui_flexibility.infrastructure;
  import uim.platform.ui_flexibility.presentation;
}
