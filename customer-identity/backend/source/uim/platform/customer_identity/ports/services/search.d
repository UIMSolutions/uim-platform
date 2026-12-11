/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the central search of the header: one term, hits over
/// customers (e-mail, name, phone, id), identity providers, screen sets,
/// site policies, consent statements, linked identities and applications
/// (users, roles and — in the provider tenant — tenants for administrators).
module uim.platform.customer_identity.ports.services.search;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct SearchHit {
  string type; /// customer | identity | statement | provider | screenSet | policy | account | user | role | tenant
  string id;
  string title;
  string description;
  string parentId; /// the customer of a linked identity
  int score; /// higher first
}

interface ISearch {
  /// Hits for the term (Read; users, roles, tenants: Admin), best first, at most top.
  SearchHit[] search(TenantId t, string term, size_t top, const Caller caller);
}
