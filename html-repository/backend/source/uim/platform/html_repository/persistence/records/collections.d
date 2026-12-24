/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Collections of the document store. Every record carries its id, tenant and
/// audit attributes; references are plain ids (they can therefore be filtered
/// without mapping).
module uim.platform.html_repository.persistence.records.collections;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

enum Collections : string {
  hosts = "hr.hosts",
  apps = "hr.apps",
  versions = "hr.versions",
  files = "hr.files",
  routes = "hr.routes",
  deployments = "hr.deployments",
  tenants = "hr.tenants",
  roles = "hr.roles",
  users = "hr.users",
  logs = "hr.logs"
}

/// Every collection (offboarding a tenant removes its records in all).
string[] allCollections() {
  import std.traits : EnumMembers;

  string[] names;
  static foreach (m; EnumMembers!Collections)
    names ~= cast(string) m;
  return names;
}
