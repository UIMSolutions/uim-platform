/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header: accounts, what lives in them,
/// provisioning requests and — for
/// administrators users, roles and (in the provider tenant) tenants.
module uim.platform.snowflake.ports.services.search;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

struct SearchHit {
  string type; /// account | connector | warehouse | database | share | snowflakeRole | request | user | role | tenant
  string id;
  string title;
  string description;
  int score; /// higher first
  string accountId; /// the account it belongs to
}

interface ISearch {
  /// Hits for the term (Read; users, roles, tenants: Admin), best first, at most top.
  SearchHit[] search(TenantId t, string term, size_t top, const Caller caller);
}
