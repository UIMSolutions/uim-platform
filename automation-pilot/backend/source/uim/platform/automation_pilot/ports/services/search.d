/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the central search of the header: one term, hits over
/// projects, templates, dev spaces, pipelines, build jobs, deployments,
/// bindings and generations (users, roles and — in the provider tenant —
/// tenants for administrators).
module uim.platform.automation_pilot.ports.services.search;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

struct SearchHit {
  string type; /// project | template | devSpace | pipeline | job | deployment | binding | generation | user | role | tenant
  string id;
  string title;
  string description;
  string parentId; /// the project of a pipeline, job, deployment, binding or generation
  int score; /// higher first
}

interface ISearch {
  /// Hits for the term (Read; users, roles, tenants: Admin), best first, at most top.
  SearchHit[] search(TenantId t, string term, size_t top, const Caller caller);
}
