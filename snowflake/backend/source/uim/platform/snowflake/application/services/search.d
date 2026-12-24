/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): accounts, connectors,
/// warehouses, databases, data product shares, Snowflake roles, provisioning
/// requests and — for administrators — users, roles and (in the provider
/// tenant) tenants. Case insensitive; exact and prefix matches of names rank
/// first. Password hashes are never searched.
module uim.platform.snowflake.application.services.search;

import std.uni : toLower;
import uim.platform.snowflake;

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
  protected SnowflakeRepositories repos;
  protected SnowflakePolicy policy;

  this(SnowflakeRepositories repos, SnowflakePolicy policy) {
    this.repos = repos;
    this.policy = policy;
  }

  SearchHit[] search(TenantId t, string text, size_t top, const Caller caller) {
    caller.require(readScope);
    auto term = text.strip.toLower;
    if (term.length == 0)
      return null;
    SearchHit[] hits;
    void hit(string type, string id, string title, string description, int score, string accountId = "") {
      if (score > 0)
        hits ~= SearchHit(type, id, title, description, score, accountId);
    }

    string[string] accounts;
    foreach (a; repos.accounts.findAll(t)) {
      accounts[a.id.value] = a.name;
      hit("account", a.id.value, a.name, a.region ~ " · " ~ cast(string) a.status, matchScore(term, a.name, a.id.value,
          a.region, a.adminEmail, a.adminFirstName ~ " " ~ a.adminLastName, a.entitlementSystemId), a.id.value);
    }
    /// The hit of something in an account: "<account> · <state>"
    void inAccount(string type, string id, string title, string accountId, string state, int score) {
      hit(type, id, title, accounts.get(accountId, accountId) ~ " · " ~ state, score * 9 / 10, accountId);
    }

    foreach (c; repos.connectors.findAll(t))
      inAccount("connector", c.id.value, c.name, c.accountId.value, cast(string) c.status, matchScore(term, c.name,
          c.id.value, c.description, c.bdcTenantId));
    foreach (w; repos.warehouses.findAll(t))
      inAccount("warehouse", w.id.value, w.name, w.accountId.value, cast(string) w.size ~ " · " ~ cast(string) w.status,
        matchScore(term, w.name, w.id.value, w.comment, cast(string) w.size));
    foreach (d; repos.databases.findAll(t))
      inAccount("database", d.id.value, d.name, d.accountId.value, cast(string) d.status, matchScore(term, d.name,
          d.id.value, d.comment));
    foreach (s; repos.shares.findAll(t))
      inAccount("share", s.id.value, s.shareName, s.accountId.value, s.dataProductId ~ " · " ~ cast(string) s.status,
        matchScore(term, s.shareName, s.id.value, s.dataProductId, s.comment));
    foreach (r; repos.snowflakeRoles.findAll(t))
      inAccount("snowflakeRole", r.id.value, r.name, r.accountId.value, r.privileges.join(", "), matchScore(term, r.name,
          r.id.value, r.description, r.privileges.join(" ")));
    foreach (q; repos.requests.findAll(t))
      hit("request", q.id.value, q.accountName, q.region ~ " · " ~ cast(string) q.status, matchScore(term, q.accountName,
          q.id.value, q.region, q.adminEmail, q.requestedBy) * 8 / 10);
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
