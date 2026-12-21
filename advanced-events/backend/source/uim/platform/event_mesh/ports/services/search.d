/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the central search of the header: one term, hits over
/// the resources of the mesh and its messages (not their payload) — and for
/// administrators users, roles and (in the provider tenant) tenants.
module uim.platform.event_mesh.ports.services.search;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

struct SearchHit {
  string type; /// broker | queue | topic | subscription | schema | application | bridge | message | user | role | tenant
  string id;
  string title;
  string description;
  int score; /// higher first
}

interface ISearch {
  /// Hits for the term (Read; users, roles, tenants: Admin), best first, at most top.
  SearchHit[] search(TenantId t, string term, size_t top, const Caller caller);
}
