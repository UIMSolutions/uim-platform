/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "projectId" or
/// "pipelineId" can therefore be filtered without mapping).
module uim.platform.build_code.persistence.records.collections;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

enum Collections : string {
  projects = "bcd.projects",
  templates = "bcd.templates",
  devSpaces = "bcd.devspaces",
  pipelines = "bcd.pipelines",
  jobs = "bcd.jobs",
  deployments = "bcd.deployments",
  bindings = "bcd.bindings",
  generations = "bcd.generations",
  tenants = "bcd.tenants",
  roles = "bcd.roles",
  users = "bcd.users",
  logs = "bcd.logs"
}

/// Every collection (offboarding a tenant removes its records in all).
string[] allCollections() {
  import std.traits : EnumMembers;

  string[] names;
  static foreach (m; EnumMembers!Collections)
    names ~= cast(string) m;
  return names;
}
