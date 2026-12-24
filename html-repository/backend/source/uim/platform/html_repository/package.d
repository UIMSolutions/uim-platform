/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HTML5 Application Repository service: app hosts (service instances with a
/// size limit), HTML5 applications with semantic versions and their static
/// files (single uploads and ZIP archives), zero-downtime deployments with
/// rollback and history, routes of the application router and content
/// delivery with ETags and an in-memory content cache — plus a tenant
/// registry with onboarding, plans and quotas (multi tenancy),
/// notifications, a central search, the built-in JWT login with users and
/// roles (identity and access management) and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.html_repository;

public {
  import uim.platform.html_repository.base;
  import uim.platform.html_repository.domain;
  import uim.platform.html_repository.ports;
  import uim.platform.html_repository.application;
  import uim.platform.html_repository.persistence;
  import uim.platform.html_repository.infrastructure;
  import uim.platform.html_repository.presentation;
}
