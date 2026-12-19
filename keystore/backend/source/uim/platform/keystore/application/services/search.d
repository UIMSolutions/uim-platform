/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): one term over the
/// keystores (name, id, description, format, level, account, application,
/// subscription, fingerprint), key entries (alias, subject, issuer, serial
/// number, fingerprint, algorithm) and stored passwords (alias, account,
/// application, description) —
/// and, for administrators, users, roles and (in the provider tenant)
/// tenants. Case insensitive; exact and prefix matches of names rank first.
/// Secrets are never searched.
module uim.platform.keystore.application.services.search;

import std.uni : toLower;
import uim.platform.keystore;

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
  protected KstRepositories repos;
  protected KstPolicy policy;

  this(KstRepositories repos, KstPolicy policy) {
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

    string[string] keystoreNames;
    foreach (k; repos.keystores.findAll(t)) {
      keystoreNames[k.id.value] = k.name;
      hit("keystore", k.id.value, k.name, (cast(string) k.format_).toUpper ~ " · " ~ cast(string) k.level ~ " · " ~ k.owner,
        "", matchScore(term, k.name, k.id.value, k.description, cast(string) k.format_, cast(string) k.level,
          k.accountId, k.applicationId, k.subscriptionId, k.fingerprint));
    }
    foreach (e; repos.entries.findAll(t))
      hit("entry", e.id.value, e.alias_, keystoreNames.get(e.keystoreId.value, e.keystoreId.value) ~ " · "
        ~ cast(string) e.entryType ~ (e.subject.length ? " · " ~ e.subject : ""), e.keystoreId.value,
        matchScore(term, e.alias_, e.id.value, e.subject, e.issuer, e.serialNumber, e.fingerprint, e.keyAlgorithm,
          e.description));
    foreach (p; repos.passwords.findAll(t))
      hit("password", p.id.value, p.alias_, p.owner ~ (p.description.length ? " · " ~ p.description : ""), "",
        matchScore(term, p.alias_, p.id.value, p.accountId, p.applicationId, p.description));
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
  assert(matchScore("erp-client.p12", "ERP-Client.p12", "x") == 100 && matchScore("erp", "ERP-Client.p12", "x") == 80);
  assert(matchScore("client", "ERP-Client.p12", "x") == 60 && matchScore("s4", "Sales", "s4-sales") == 40);
  assert(matchScore("uim demo", "x", "y", "CN=shop, O=UIM Demo") == 20 && matchScore("zzz", "x", "y") == 0);
}
