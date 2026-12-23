/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): one term over connections
/// and the assets visible to the caller (name, description, source system,
/// folder, dimensions, measures, tags) — and, for administrators, users,
/// roles and (in the provider tenant) tenants. Case insensitive; exact and prefix matches
/// of names rank first. Password hashes are never searched.
module uim.platform.analytics.application.services.search;

import std.uni : toLower;
import uim.platform.analytics;

mixin(ShowModule!());

@safe:

/// Most hits of one search.
enum size_t maxSearchHits = 50;

private string joined(const string[] parts...) {
  return parts.filter!(p => p.length > 0).join(" · ");
}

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
  protected AnalyticsRepositories repos;
  protected AnalyticsPolicy policy;

  this(AnalyticsRepositories repos, AnalyticsPolicy policy) {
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

    string[string] connections;
    foreach (c; repos.connections.findAll(t)) {
      connections[c.id.value] = c.name;
      hit("connection", c.id.value, c.name, joined(cast(string) c.connectionType, c.sourceSystem, cast(string) c.status),
        matchScore(term, c.name, c.id.value, c.description, c.sourceSystem, c.url, c.defaultSchema,
          cast(string) c.connectionType));
    }
    auto administrator = caller.has(adminScope);
    foreach (a; repos.assets.findAll(t)) {
      if (!caller.trusted && !a.visibleTo(caller.user, administrator))
        continue;
      auto labels = (a.dimensions ~ a.measures ~ a.tags).join(" ");
      hit("asset", a.id.value, a.name, joined(cast(string) a.kind, cast(string) a.status, a.folder,
          connections.get(a.connectionId.value, "")),
        matchScore(term, a.name, a.id.value, a.description, a.sourceSystem, a.folder, labels, cast(string) a.kind));
    }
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
  assert(matchScore("revenue", "Revenue", "x") == 100 && matchScore("rev", "Revenue", "x") == 80);
  assert(matchScore("venue", "Revenue", "x") == 60 && matchScore("p1", "Z", "p1") == 40);
  assert(matchScore("margin", "x", "y", "eu", "region Margin") == 20 && matchScore("zzz", "x", "y") == 0);
  assert(joined("a", "", "b") == "a · b");
}
