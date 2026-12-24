/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the central search of the header: one term, hits over
/// situation templates, situations, actions and automation rules — and for
/// administrators users, roles and (in the provider tenant) tenants.
module uim.platform.situation_automation.ports.services.search;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

struct SearchHit {
  string type; /// template | situation | action | rule | user | role | tenant
  string id;
  string title;
  string description;
  int score; /// higher first
  string situationTemplateId; /// the template it belongs to
}

interface ISearch {
  /// Hits for the term (Read; users, roles, tenants: Admin), best first, at most top.
  SearchHit[] search(TenantId t, string term, size_t top, const Caller caller);
}
