/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the central search of the header: one term, hits over
/// integration packages, flows, mappings, API proxies and products, queues,
/// topic subscriptions, trading partners, messages (by correlation id),
/// webhooks and service accounts (users, roles and — in the provider tenant
/// — tenants for administrators).
module uim.platform.integration_suite.ports.services.search;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct SearchHit {
  string type; /// package | flow | mapping | apiProxy | apiProduct | queue | subscription | partner | message | webhook | account | user | role | tenant
  string id;
  string title;
  string description;
  string parentId; /// e.g. the package of a flow, the flow of a message
  int score; /// higher first
}

interface ISearch {
  /// Hits for the term (Read; users, roles, tenants: Admin), best first, at most top.
  SearchHit[] search(TenantId t, string term, size_t top, const Caller caller);
}
