/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Responsibility Management Service (SAP BTP Responsibility Management
/// style): team categories, team types, a team hierarchy, team members with
/// RACI roles and member functions; responsibility contexts per business
/// object type with rules (direct assignment, business rule expressions,
/// team based, hierarchical escalation) and definitions (global, regional
/// and site scope, validity periods); the agent determination with its log
/// — plus the built-in JWT login with users and roles (identity and access
/// management) and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.responsibility;

public {
  import uim.service;
  import uim.service.presentation.odata;
  import uim.service.presentation.cli;
  import uim.platform.responsibility.domain;
  import uim.platform.responsibility.ports;
  import uim.platform.responsibility.application;
  import uim.platform.responsibility.persistence;
  import uim.platform.responsibility.infrastructure;
  import uim.platform.responsibility.presentation;
}
