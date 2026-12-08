/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the central search of the header: one term, hits over
/// instances, flags and rules (and users and roles for administrators).
module uim.platform.feature_flags.ports.services.search;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

struct SearchHit {
  string type; /// instance | flag | rule | user | role
  string id;
  string title;
  string description;
  string parentId; /// the flag of a rule, the instance of a flag
  int score; /// higher first
}

interface ISearch {
  /// Hits for the term (Read; users and roles: Admin), best first, at most top.
  SearchHit[] search(TenantId t, string term, size_t top, const Caller caller);
}
