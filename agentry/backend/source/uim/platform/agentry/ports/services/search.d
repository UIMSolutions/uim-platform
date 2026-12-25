/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.ports.services.search;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

struct SearchHit {
  string type; /// resource, e.g. "apps" (see frontend navigation)
  string id;
  string title;
  string description;
  int score;
}

/// Central search over all resources the caller may read.
interface ISearch {
  SearchHit[] search(TenantId tenantId, string term, size_t limit, const string[] scopes);
}
