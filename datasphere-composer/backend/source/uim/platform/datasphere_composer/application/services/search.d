/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): data providers, data
/// products, unification rules, source configurations, attribute mappings,
/// customer profiles and composition runs — and for
/// administrators — users, roles and (in the provider tenant) tenants. Case
/// insensitive; exact and prefix matches of names rank first. Credentials and
/// password hashes are never searched.
module uim.platform.datasphere_composer.application.services.search;

import std.uni : toLower;
import uim.platform.datasphere_composer;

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
  protected ComposerRepositories repos;
  protected ComposerPolicy policy;

  this(ComposerRepositories repos, ComposerPolicy policy) {
    this.repos = repos;
    this.policy = policy;
  }

  SearchHit[] search(TenantId t, string text, size_t top, const Caller caller) {
    caller.require(readScope);
    auto term = text.strip.toLower;
    if (term.length == 0)
      return null;
    SearchHit[] hits;
    void hit(string type, string id, string title, string description, int score, string parentId = "") {
      if (score > 0)
        hits ~= SearchHit(type, id, title, description, score, parentId);
    }

    string[string] providers, products;
    foreach (p; repos.providers.findAll(t)) {
      providers[p.id.value] = p.name;
      hit("provider", p.id.value, p.name, p.description.length ? p.description : cast(string) p.systemType,
        matchScore(term, p.name, p.id.value, p.description, cast(string) p.systemType, p.region, p.connectionUrl));
    }
    foreach (p; repos.products.findAll(t)) {
      products[p.id.value] = p.name;
      hit("product", p.id.value, p.name, providers.get(p.providerId.value, "") ~ (p.namespace.length ? " · " ~ p.namespace : ""),
        matchScore(term, p.name, p.id.value, p.description, p.namespace, p.attributeNames.join(" ")), p.providerId.value);
    }
    foreach (r; repos.rules.findAll(t))
      hit("rule", r.id.value, r.name, r.identifierAttributes.join(", ") ~ " · " ~ cast(string) r.model,
        matchScore(term, r.name, r.id.value, r.description, r.identifierAttributes.join(" ")));
    foreach (c; repos.configs.findAll(t))
      hit("config", c.id.value, c.name, products.get(c.dataProductId.value, "") ~ " · " ~ cast(string) c.qualityRank,
        matchScore(term, c.name, c.id.value) * 9 / 10, c.dataProductId.value);
    foreach (m; repos.mappings.findAll(t))
      hit("mapping", m.id.value, m.name, cast(string) m.transformation,
        matchScore(term, m.sourceAttributeName, m.id.value, m.targetAttributeName) * 8 / 10, m.configId.value);
    foreach (p; repos.profiles.findAll(t))
      hit("profile", p.id.value, p.name, [p.email, p.city, p.externalId].filter!(s => s.length).join(" · "),
        max(matchScore(term, p.name, p.id.value, p.email, p.phone, p.city, p.company, p.externalId),
          matchScore(term, p.email, p.email)));
    foreach_reverse (r; repos.runs.findAll(t))
      hit("run", r.id.value, r.name, cast(string) r.status ~ " · " ~ isoTimeText(r.startedAt),
        matchScore(term, r.name, r.id.value, r.description) / 2);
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
