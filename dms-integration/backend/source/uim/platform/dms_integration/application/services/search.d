/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): one term over repositories,
/// folders (name, path) and the documents visible to the caller (name,
/// description, file name, tags, type, external id) — and, for
/// administrators, users, roles and (in the provider tenant) tenants. Case insensitive; exact and prefix matches
/// of names rank first. Password hashes are never searched.
module uim.platform.dms_integration.application.services.search;

import std.uni : toLower;
import uim.platform.dms_integration;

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
  protected DmsRepositories repos;
  protected DmsPolicy policy;
  protected IClock clock;

  this(DmsRepositories repos, DmsPolicy policy, IClock clock) {
    this.repos = repos;
    this.policy = policy;
    this.clock = clock;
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

    string[string] repositories;
    foreach (r; repos.repositories.findAll(t)) {
      repositories[r.id.value] = r.name;
      hit("repository", r.id.value, r.name, joined(cast(string) r.repositoryType, cast(string) r.status),
        matchScore(term, r.name, r.id.value, r.description, r.externalUrl, cast(string) r.repositoryType));
    }
    string[string] paths;
    foreach (f; repos.folders.findAll(t)) {
      paths[f.id.value] = f.path;
      hit("folder", f.id.value, f.name, joined(repositories.get(f.repositoryId.value, ""), f.path),
        matchScore(term, f.name, f.id.value, f.description, f.path));
    }
    auto at = clock.now;
    foreach (d; repos.documents.findAll(t)) {
      if (!mayAccessDocument(repos, t, d, caller, PermissionLevel.read, at))
        continue;
      hit("document", d.id.value, d.name, joined(cast(string) d.documentType, cast(string) d.status, d.versionLabel,
          repositories.get(d.repositoryId.value, "") ~ paths.get(d.folderId.value, "")),
        matchScore(term, d.name, d.id.value, d.description, d.fileName, d.tags.join(" "), d.externalId,
          cast(string) d.documentType));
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
  assert(matchScore("contract", "Contract", "x") == 100 && matchScore("con", "Contract", "x") == 80);
  assert(matchScore("tract", "Contract", "x") == 60 && matchScore("p1", "Z", "p1") == 40);
  assert(matchScore("legal", "x", "y", "eu", "tags Legal") == 20 && matchScore("zzz", "x", "y") == 0);
  assert(joined("a", "", "b") == "a · b");
}
