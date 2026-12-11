/// The central search of the header (ISearch): one term over the customers
/// (e-mail, name, phone, id, segments), linked identities (external id,
/// provider e-mail), identity providers, screen sets, site policies,
/// consent statements and applications — and, for administrators, users,
/// roles and (in the provider tenant) tenants. Case insensitive; exact and
/// prefix matches of names rank first.
module uim.platform.customer_identity.application.services.search;

import std.uni : toLower;
import uim.platform.customer_identity;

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
  protected CidRepositories repos;
  protected CidPolicy policy;

  this(CidRepositories repos, CidPolicy policy) {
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

    string[string] emails;
    foreach (c; repos.customers.findAll(t)) {
      emails[c.id.value] = c.email;
      hit("customer", c.id.value, c.fullName, c.email ~ " · " ~ cast(string) c.status, "", max(matchScore(term,
          c.email, c.id.value, c.phone, c.segments.join(" ")), matchScore(term, c.fullName, c.id.value),
          matchScore(term, c.lastName, c.id.value)));
    }
    foreach (x; repos.identities.findAll(t))
      hit("identity", x.id.value, x.providerId ~ " · " ~ x.externalId, emails.get(x.customerId.value,
          x.customerId.value), x.customerId.value, matchScore(term, x.externalId, x.id.value, x.email, x.displayName) / 2);
    foreach (p; repos.providers.findAll(t))
      hit("provider", p.id.value, p.name, cast(string) p.providerType ~ " · " ~ cast(string) p.status, "",
        matchScore(term, p.name, p.id.value, p.description, p.clientId, p.issuerUrl));
    foreach (s; repos.screenSets.findAll(t))
      hit("screenSet", s.id.value, s.name, cast(string) s.flow ~ " · " ~ s.version_ ~ " · " ~ cast(string) s.status, "",
        matchScore(term, s.name, s.id.value, s.description, cast(string) s.flow));
    foreach (p; repos.policies.findAll(t))
      hit("policy", p.id.value, p.name, p.active ? "active" : p.description, "", matchScore(term, p.name, p.id.value,
          p.description));
    foreach (s; repos.statements.findAll(t))
      hit("statement", s.id.value, s.name, cast(string) s.consentType ~ " · " ~ s.version_, "", matchScore(term, s.name,
          s.id.value, s.description, cast(string) s.consentType));
    foreach (a; repos.accounts.findAll(t))
      hit("account", a.id.value, a.name, a.id.value ~ " · " ~ a.scopes.join(", "), "", matchScore(term, a.name,
          a.id.value, a.description));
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
  assert(matchScore("ada lovelace", "Ada Lovelace", "x") == 100 && matchScore("ada", "Ada Lovelace", "x") == 80);
  assert(matchScore("love", "Ada Lovelace", "x") == 60 && matchScore("c12", "Bob", "c12") == 40);
  assert(matchScore("vip", "x", "y", "vip newsletter") == 20 && matchScore("zzz", "x", "y") == 0);
}
