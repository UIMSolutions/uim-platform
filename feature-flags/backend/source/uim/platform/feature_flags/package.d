/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Feature Flags (in the style of the SAP Feature Flags service for SAP
/// BTP): service instances group the flags of an application; boolean,
/// string, number and json flags with variations are switched on and off
/// without a deployment; targeting rules (identifiers, sticky percentage
/// rollouts, context attributes) decide who gets which variation; the
/// evaluation API answers the applications — plus temporary flags with
/// expiry, notifications, a central search, the built-in JWT login with
/// users and roles (identity and access management) and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.feature_flags;

public {
  import uim.service;
  import uim.service.presentation.odata;
  import uim.service.presentation.cli;
  import uim.platform.feature_flags.domain;
  import uim.platform.feature_flags.ports;
  import uim.platform.feature_flags.application;
  import uim.platform.feature_flags.persistence;
  import uim.platform.feature_flags.infrastructure;
  import uim.platform.feature_flags.presentation;
}
