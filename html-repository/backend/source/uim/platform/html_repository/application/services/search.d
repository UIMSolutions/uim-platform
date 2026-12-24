/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): app hosts (name, subaccount,
/// labels), applications (name, title, cloud service, labels), versions
/// (version code, description), files (path), routes (source, name) and —
/// for administrators — users, roles and (in the provider tenant) tenants.
/// Case insensitive; exact and prefix matches of names rank first. Password
/// hashes are never searched.
module uim.platform.html_repository.application.services.search;

import std.uni : toLower;
import uim.platform.html_repository;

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
  protected HtmlRepositoryRepositories repos;
  protected HtmlRepositoryPolicy policy;

  this(HtmlRepositoryRepositories repos, HtmlRepositoryPolicy policy) {
    this.repos = repos;
    this.policy = policy;
  }

  SearchHit[] search(TenantId t, string text, size_t top, const Caller caller) {
    caller.require(readScope);
    auto term = text.strip.toLower;
    if (term.length == 0)
      return null;
    SearchHit[] hits;
    void hit(string type, string id, string title, string description, int score, string appId = "") {
      if (score > 0)
        hits ~= SearchHit(type, id, title, description, score, appId);
    }

    string[string] hosts, apps;
    foreach (h; repos.hosts.findAll(t)) {
      hosts[h.id.value] = h.name;
      hit("host", h.id.value, h.name, cast(string) h.plan ~ " · " ~ h.sizeLimitMb.to!string ~ " MB · " ~ cast(string) h.status,
        matchScore(term, h.name, h.id.value, h.description, h.subaccountId, h.labels.join(" ")));
    }
    foreach (a; repos.apps.findAll(t)) {
      apps[a.id.value] = a.name;
      hit("app", a.id.value, a.title.length ? a.title : a.name, a.name ~ " · " ~ hosts.get(a.appHostId.value, "") ~ " · "
        ~ cast(string) a.status ~ (a.activeVersionCode.length ? " " ~ a.activeVersionCode : ""),
        max(matchScore(term, a.name, a.id.value, a.description, a.cloudService, a.labels.join(" ")),
          matchScore(term, a.title, a.id.value)), a.id.value);
    }
    foreach (v; repos.versions.findAll(t))
      hit("version", v.id.value, apps.get(v.appId.value, v.appId.value) ~ " " ~ v.versionCode, cast(string) v.status
        ~ " · " ~ v.fileCount.to!string ~ " files", matchScore(term, v.versionCode, v.id.value, v.description, apps.get(v.appId.value, "")) * 8 / 10,
        v.appId.value);
    foreach (r; repos.routes.findAll(t))
      hit("route", r.id.value, r.name, r.source ~ " → " ~ apps.get(r.appId.value, r.appId.value),
        max(matchScore(term, r.name, r.id.value, r.description), matchScore(term, r.source, r.source)) * 9 / 10,
        r.appId.value);
    foreach (f; repos.files.findAll(t))
      hit("file", f.id.value, f.path, apps.get(f.appId.value, "") ~ " · " ~ humanSize(f.size),
        max(matchScore(term, f.name, f.id.value), matchScore(term, f.path, f.path)) * 5 / 10, f.appId.value);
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
  assert(matchScore("orders ui", "Orders UI", "x") == 100 && matchScore("orders", "Orders UI", "x") == 80);
  assert(matchScore("ui", "Orders UI", "x") == 60 && matchScore("p1", "Z", "p1") == 40);
  assert(matchScore("demo", "x", "y", "a demo") == 20 && matchScore("zzz", "x", "y") == 0);
}
