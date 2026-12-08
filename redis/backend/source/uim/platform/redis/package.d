/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Redis on SAP BTP, hyperscaler option: a catalog of service plans,
/// Redis service instances on AWS, Azure, GCP or Alibaba Cloud with their
/// configuration and status network, service bindings with generated
/// credentials, network access rules, backups with restore and the cache
/// entries of the instances (TTL, eviction by the maxmemory policy, hit and
/// miss counters) — plus the built-in JWT login with users and roles
/// (identity and access management) and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.redis;

public {
  import uim.service;
  import uim.service.presentation.odata;
  import uim.service.presentation.cli;
  import uim.platform.redis.domain;
  import uim.platform.redis.ports;
  import uim.platform.redis.application;
  import uim.platform.redis.persistence;
  import uim.platform.redis.infrastructure;
  import uim.platform.redis.presentation;
}
