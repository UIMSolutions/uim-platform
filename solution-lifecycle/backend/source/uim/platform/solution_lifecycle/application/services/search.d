/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): solutions (MTA id, space,
/// modules), archives (file name, version), operations, subscriptions and —
/// for administrators — users, roles and (in the provider tenant) tenants.
/// Case insensitive; exact and prefix matches of names rank first. Password
/// hashes are never searched.
module uim.platform.solution_lifecycle.application.services.search;

import std.uni : toLower;
import uim.platform.solution_lifecycle;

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
  protected SolutionLifecycleRepositories repos;
  protected SolutionLifecyclePolicy policy;

  this(SolutionLifecycleRepositories repos, SolutionLifecyclePolicy policy) {
    this.repos = repos;
    this.policy = policy;
  }

  SearchHit[] search(TenantId t, string text, size_t top, const Caller caller) {
    caller.require(readScope);
    auto term = text.strip.toLower;
    if (term.length == 0)
      return null;
    SearchHit[] hits;
    void hit(string type, string id, string title, string description, int score) {
      if (score > 0)
        hits ~= SearchHit(type, id, title, description, score);
    }

    static string joined(string[] parts...) {
      return parts.filter!(p => p.length > 0).join(" · ");
    }

    foreach (m; repos.solutions.findAll(t))
      hit("solution", m.id.value, m.mtaId, joined(m.mtaVersion, m.spaceId, cast(string) m.status),
        matchScore(term, m.mtaId, m.id.value, m.description, m.spaceId, m.namespace_, m.mtaVersion,
          m.modules.map!(x => x.name).join(" ")));
    foreach (a; repos.archives.findAll(t))
      hit("archive", a.id.value, a.mtaId ~ " " ~ a.mtaVersion, joined(a.fileName, a.namespace_), matchScore(term,
          a.mtaId ~ " " ~ a.mtaVersion, a.id.value, a.fileName, a.description, a.namespace_,
          a.modules.map!(x => x.name).join(" ")) * 9 / 10);
    foreach (s; repos.subscriptions.findAll(t))
      hit("subscription", s.id.value, s.mtaId, joined(s.providerTenantId.value, cast(string) s.status),
        matchScore(term, s.mtaId, s.id.value, s.providerTenantId.value, s.mtaVersion) * 8 / 10);
    foreach (o; repos.operations.findAll(t))
      hit("operation", o.id.value, o.mtaId ~ " " ~ o.mtaVersion, joined(cast(string) o.operationType, cast(string) o.status,
          o.createdBy.value), matchScore(term, o.mtaId ~ " " ~ o.mtaVersion, o.id.value, cast(string) o.operationType,
          o.createdBy.value, o.errorMessage) * 5 / 10);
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
