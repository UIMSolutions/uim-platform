/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): one term over the names,
/// ids, descriptions, labels and owners of instances, flags and rules —
/// and, for administrators, users and roles. Case insensitive; exact and
/// prefix matches of names rank first.
module uim.platform.feature_flags.application.services.search;

import std.uni : toLower;
import uim.platform.feature_flags;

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
  protected FflRepositories repos;

  this(FflRepositories repos) {
    this.repos = repos;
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

    string[string] instanceNames;
    foreach (i; repos.instances.findAll(t)) {
      instanceNames[i.id.value] = i.name;
      hit("instance", i.id.value, i.name, cast(string) i.environment ~ (i.description.length ? " · " ~ i.description : ""),
        "", matchScore(term, i.name, i.id.value, i.description, i.labels.join(" "), cast(string) i.environment));
    }
    string[string] flagNames;
    foreach (f; repos.flags.findAll(t)) {
      flagNames[f.id.value] = f.name;
      auto where = instanceNames.get(f.instanceId.value, f.instanceId.value);
      hit("flag", f.id.value, f.name, where ~ " · " ~ cast(string) f.state ~ (f.description.length ? " · " ~ f.description : ""),
        f.instanceId.value, matchScore(term, f.name, f.id.value, f.description, f.owner, f.labels.join(" ")));
    }
    foreach (r; repos.rules.findAll(t))
      hit("rule", r.id.value, r.name, flagNames.get(r.flagId.value, r.flagId.value) ~ " · " ~ ruleSummary(r),
        r.flagId.value, matchScore(term, r.name, r.id.value, r.description, r.attribute, r.identifiers.join(" "),
        r.values.join(" ")));
    if (caller.has(adminScope)) {
      foreach (u; repos.users.findAll(t))
        hit("user", u.id.value, u.displayName.length ? u.displayName : u.id.value, u.id.value ~ (u.email.length
            ? " · " ~ u.email : ""), "", max(matchScore(term, u.displayName, u.id.value, u.email),
            matchScore(term, u.id.value, u.id.value)));
      foreach (r; repos.roles.findAll(t))
        hit("role", r.id.value, r.name, r.description, "", matchScore(term, r.name, r.id.value, r.description));
    }
    hits.sort!((a, b) => a.score != b.score ? a.score > b.score : a.title < b.title);
    auto limit = min(top == 0 ? 20 : top, maxSearchHits);
    return hits.length > limit ? hits[0 .. limit] : hits;
  }
}

///
unittest {
  assert(matchScore("dark", "dark", "x") == 100 && matchScore("dark", "dark-mode", "x") == 80);
  assert(matchScore("mode", "dark-mode", "x") == 60 && matchScore("f12", "Checkout", "f12") == 40);
  assert(matchScore("team", "x", "y", "owned by team ops") == 20 && matchScore("zzz", "x", "y") == 0);
}
