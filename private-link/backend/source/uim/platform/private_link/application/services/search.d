/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): service instances (name,
/// resource id, region, labels), private endpoints (host name, IP address),
/// bindings (application) and — for administrators — users, roles and (in
/// the provider tenant) tenants. Case insensitive; exact and prefix matches
/// of names rank first. Password hashes are never searched.
module uim.platform.private_link.application.services.search;

import std.uni : toLower;
import uim.platform.private_link;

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
  protected PrivateLinkRepositories repos;
  protected PrivateLinkPolicy policy;

  this(PrivateLinkRepositories repos, PrivateLinkPolicy policy) {
    this.repos = repos;
    this.policy = policy;
  }

  SearchHit[] search(TenantId t, string text, size_t top, const Caller caller) {
    caller.require(readScope);
    auto term = text.strip.toLower;
    if (term.length == 0)
      return null;
    SearchHit[] hits;
    void hit(string type, string id, string title, string description, int score, string instanceId = "") {
      if (score > 0)
        hits ~= SearchHit(type, id, title, description, score, instanceId);
    }

    string[string] instances;
    foreach (i; repos.instances.findAll(t)) {
      instances[i.id.value] = i.name;
      hit("instance", i.id.value, i.name, (cast(string) i.iaasProvider).toUpper ~ " · "
        ~ i.region ~ " · " ~ cast(string) i.status, matchScore(term, i.name, i.id.value, i.description, i.resourceId,
          i.region, i.subaccountId, i.labels.join(" ")), i.id.value);
    }
    foreach (e; repos.endpoints.findAll(t))
      hit("endpoint", e.id.value, e.name, instances.get(e.serviceInstanceId.value, "") ~ (e.hostname.length ? " · "
          ~ e.hostname : "") ~ " · " ~ cast(string) e.status, max(matchScore(term, e.name, e.id.value, e.description,
          e.providerEndpointId), matchScore(term, e.hostname, e.privateIpAddress)) * 9 / 10, e.serviceInstanceId.value);
    foreach (b; repos.bindings.findAll(t))
      hit("binding", b.id.value, b.name, instances.get(b.serviceInstanceId.value, "") ~ " · " ~ b.applicationId ~ " · "
        ~ cast(string) b.status, max(matchScore(term, b.name, b.id.value, b.description),
          matchScore(term, b.applicationId, b.applicationId)) * (b.isActive ? 8 : 4) / 10, b.serviceInstanceId.value);
    if (caller.has(adminScope)) {
      foreach (u; repos.users.findAll(t))
        hit("user", u.id.value, u.displayName.length ? u.displayName : u.id.value, u.id.value ~ (u.email.length
            ? " · " ~ u.email : ""), max(matchScore(term, u.displayName, u.id.value, u.email),
            matchScore(term, u.id.value, u.id.value)));
      foreach (r; repos.roles.findAll(t))
        hit("role", r.id.value, r.name, r.description, matchScore(term, r.name, r.id.value, r.description));
      if (t.value == policy.providerTenant)
        foreach (e; repos.tenants.findAll(t))
          hit("tenant", e.id.value, e.name, e.id.value ~ " · " ~ cast(string) e.plan ~ " · " ~ cast(string) e.status,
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
  assert(matchScore("orders db", "Orders DB", "x") == 100 && matchScore("orders", "Orders DB", "x") == 80);
  assert(matchScore("db", "Orders DB", "x") == 60 && matchScore("p1", "Z", "p1") == 40);
  assert(matchScore("demo", "x", "y", "a demo") == 20 && matchScore("zzz", "x", "y") == 0);
}
