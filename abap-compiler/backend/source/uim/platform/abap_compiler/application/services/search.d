/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): one term over the programs
/// (name, id, title, package, type, source code) and compilation jobs
/// (program, id, status) — and, for administrators, users, roles and (in
/// the provider tenant) tenants. Case insensitive; exact and prefix matches
/// of names rank first. Password hashes are never searched.
module uim.platform.abap_compiler.application.services.search;

import std.uni : toLower;
import uim.platform.abap_compiler;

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
  protected AbapRepositories repos;
  protected AbapPolicy policy;

  this(AbapRepositories repos, AbapPolicy policy) {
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

    foreach (p; repos.programs.findAll(t))
      hit("program", p.id.value, p.name, p.title.length ? p.title : cast(string) p.programType,
        max(matchScore(term, p.name, p.id.value, p.title, p.packageName, cast(string) p.programType),
          p.sourceCode.toLower.canFind(term) ? 10 : 0));
    auto jobs = repos.jobs.findAll(t);
    foreach_reverse (j; jobs)
      hit("job", j.id.value, j.programName.length ? j.programName : j.id.value,
        cast(string) j.status ~ " · " ~ isoTimeText(j.startedAt), matchScore(term, j.programName, j.id.value,
          cast(string) j.status) / 2);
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
  assert(matchScore("zuim_hello", "ZUIM_HELLO", "x") == 100 && matchScore("zuim", "ZUIM_HELLO", "x") == 80);
  assert(matchScore("hello", "ZUIM_HELLO", "x") == 60 && matchScore("p1", "Z", "p1") == 40);
  assert(matchScore("demo", "x", "y", "$TMP", "ZUIM_DEMO") == 20 && matchScore("zzz", "x", "y") == 0);
}
