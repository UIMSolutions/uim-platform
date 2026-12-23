/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): applications, their pages, data
/// entities, connections, flows and builds, UI components and — for
/// administrators — users, roles and (in the provider tenant) tenants. Case
/// insensitive; exact and prefix matches of names rank first. Credentials and
/// password hashes are never searched.
module uim.platform.build_apps.application.services.search;

import std.uni : toLower;
import uim.platform.build_apps;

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
  protected BuildAppsRepositories repos;
  protected BuildAppsPolicy policy;

  this(BuildAppsRepositories repos, BuildAppsPolicy policy) {
    this.repos = repos;
    this.policy = policy;
  }

  SearchHit[] search(TenantId t, string text, size_t top, const Caller caller) {
    caller.require(readScope);
    auto term = text.strip.toLower;
    if (term.length == 0)
      return null;
    SearchHit[] hits;
    void hit(string type, string id, string title, string description, int score, string applicationId = "") {
      if (score > 0)
        hits ~= SearchHit(type, id, title, description, score, applicationId);
    }

    string[string] apps;
    foreach (a; repos.applications.findAll(t)) {
      apps[a.id.value] = a.name;
      hit("application", a.id.value, a.name, a.description.length ? a.description : cast(string) a.status,
        matchScore(term, a.name, a.id.value, a.description, a.owner.value, cast(string) a.appType), a.id.value);
    }
    /// The content of an application: its name says where the hit is.
    void content(E)(string type, E[] items, string delegate(E) @safe extra) {
      foreach (e; items)
        hit(type, e.id.value, e.name, apps.get(e.applicationId.value, "") ~ (extra(e).length ? " · " ~ extra(e) : ""),
          matchScore(term, e.name, e.id.value, e.description, extra(e)) * 9 / 10, e.applicationId.value);
    }

    content("page", repos.pages.findAll(t), (Page p) => p.route);
    content("entity", repos.entities.findAll(t), (DataEntity e) => e.fieldNames.join(", "));
    content("connection", repos.connections.findAll(t), (DataConnection c) => c.usesDestination ? c.destinationName : c.baseUrl);
    content("flow", repos.flows.findAll(t), (LogicFlow f) => cast(string) f.trigger);
    foreach (c; repos.components.findAll(t))
      hit("component", c.id.value, c.name, c.description.length ? c.description : cast(string) c.category,
        matchScore(term, c.name, c.id.value, c.description, cast(string) c.category) * 9 / 10);
    foreach_reverse (b; repos.builds.findAll(t))
      hit("build", b.id.value, b.name, cast(string) b.buildStatus ~ " · " ~ isoTimeText(b.startedAt),
        matchScore(term, b.name, b.id.value, b.version_) / 2, b.applicationId.value);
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
  assert(matchScore("field service", "Field Service", "x") == 100 && matchScore("field", "Field Service", "x") == 80);
  assert(matchScore("serv", "Field Service", "x") == 60 && matchScore("p1", "Z", "p1") == 40);
  assert(matchScore("demo", "x", "y", "a demo") == 20 && matchScore("zzz", "x", "y") == 0);
}
