/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): one term over the
/// destinations (name, id, URL, description, type, authentication, Cloud
/// Connector location, service instance, additional properties), fragments
/// and certificates (name, subject, issuer, serial number, fingerprint) —
/// and, for administrators, users, roles and (in the provider tenant)
/// tenants. Case insensitive; exact and prefix matches of names rank first.
/// Secrets are never searched.
module uim.platform.destination.application.services.search;

import std.uni : toLower;
import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// Most hits of one search.
enum size_t maxSearchHits = 50;

/// How well a term matches: 100 exact name, 80 name prefix, 60 in the name,
/// 40 in the id, 20 in the other texts, 0 no match.
int matchScore(string term, string name, string id, const string[] others...) {
  auto n = name.toLower;
  if (n == term)
    return 100;
  if (n.startsWith(term))
    return 80;
  if (n.canFind(term))
    return 60;
  if (id.toLower.canFind(term))
    return 40;
  foreach (o; others)
    if (o.toLower.canFind(term))
      return 20;
  return 0;
}

class SearchService : ISearch {
  protected DstRepositories repos;
  protected DstPolicy policy;

  this(DstRepositories repos, DstPolicy policy) {
    this.repos = repos;
    this.policy = policy;
  }

  SearchHit[] search(TenantId t, string text, size_t top, const Caller caller) {
    caller.require(readScope);
    auto term = text.strip.toLower;
    if (term.length == 0)
      return null;
    SearchHit[] hits;
    void hit(string type, string id, string title, string description, string parent, int score) {
      if (score > 0)
        hits ~= SearchHit(type, id, title, description, parent, score);
    }

    foreach (d; repos.destinations.findAll(t))
      hit("destination", d.id.value, d.name, cast(string) d.destinationType ~ " · " ~ cast(string) d.authentication
        ~ (d.url.length ? " · " ~ d.url : ""), "", matchScore(term, d.name, d.id.value, d.url, d.description,
          cast(string) d.destinationType, cast(string) d.authentication, d.locationId, d.serviceInstance, d.user,
          d.clientId, d.properties.join(" ")));
    foreach (f; repos.fragments.findAll(t))
      hit("fragment", f.id.value, f.name, f.overrides.join(", ") ~ (f.description.length ? " · " ~ f.description : ""),
        "", matchScore(term, f.name, f.id.value, f.description, f.url, f.properties.join(" ")));
    foreach (c; repos.certificates.findAll(t))
      hit("certificate", c.id.value, c.name, cast(string) c.kind ~ (c.subject.length ? " · " ~ c.subject : ""), "",
        matchScore(term, c.name, c.id.value, c.subject, c.issuer, c.serialNumber, c.fingerprint, c.description));
    if (caller.has(adminScope)) {
      foreach (u; repos.users.findAll(t))
        hit("user", u.id.value, u.displayName.length ? u.displayName : u.id.value, u.id.value ~ (u.email.length
            ? " · " ~ u.email : ""), "", max(matchScore(term, u.displayName, u.id.value, u.email),
            matchScore(term, u.id.value, u.id.value)));
      foreach (r; repos.roles.findAll(t))
        hit("role", r.id.value, r.name, r.description, "", matchScore(term, r.name, r.id.value, r.description));
      if (t.value == policy.providerTenant)
        foreach (e; repos.tenants.findAll(t))
          hit("tenant", e.id.value, e.name, e.id.value ~ " · " ~ cast(string) e.plan ~ " · " ~ cast(string) e.status, "",
            max(matchScore(term, e.name, e.id.value, e.description, e.contactEmail), matchScore(term, e.id.value,
              e.id.value)));
    }
    hits.sort!((a, b) => a.score != b.score ? a.score > b.score : a.title < b.title);
    auto limit = min(top == 0 ? 20 : top, maxSearchHits);
    return hits.length > limit ? hits[0 .. limit] : hits;
  }
}

///
unittest {
  assert(matchScore("erp_backend", "ERP_Backend", "x") == 100 && matchScore("erp", "ERP_Backend", "x") == 80);
  assert(matchScore("backend", "ERP_Backend", "x") == 60 && matchScore("s4", "Sales", "s4-sales") == 40);
  assert(matchScore("sap-client", "x", "y", "sap-client=100") == 20 && matchScore("zzz", "x", "y") == 0);
}
