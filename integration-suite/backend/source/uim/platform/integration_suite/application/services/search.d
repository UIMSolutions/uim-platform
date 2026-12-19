/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): one term over packages,
/// flows, mappings, API proxies and products, queues, subscriptions,
/// trading partners, messages (correlation id), webhooks and service
/// accounts; users, roles and (provider tenant) tenants for administrators.
/// Hits are ranked by matchScore.
module uim.platform.integration_suite.application.services.search;

import std.uni : toLower;
import uim.platform.integration_suite;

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
  protected IsuRepositories repos;
  protected IsuPolicy policy;

  this(IsuRepositories repos, IsuPolicy policy) {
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

    foreach (p; repos.packages.findAll(t))
      hit("package", p.id.value, p.name, cast(string) p.status ~ " · " ~ p.version_ ~ (p.shortText.length
          ? " · " ~ p.shortText : ""), "", matchScore(term, p.name, p.id.value, p.shortText, p.description,
          p.vendor, p.category, p.tags.join(" ")));
    foreach (f; repos.flows.findAll(t))
      hit("flow", f.id.value, f.name, cast(string) f.runtimeStatus ~ " · " ~ cast(string) f.senderAdapter ~ " → "
          ~ cast(string) f.receiverAdapter, f.packageId, matchScore(term, f.name, f.id.value, f.description,
          f.senderEndpoint, f.receiverEndpoint));
    foreach (m; repos.mappings.findAll(t))
      hit("mapping", m.id.value, m.name, cast(string) m.sourceStandard ~ " → " ~ cast(string) m.targetStandard,
        m.packageId, matchScore(term, m.name, m.id.value, m.description, m.sourceSchema, m.targetSchema));
    foreach (a; repos.apiProxies.findAll(t))
      hit("apiProxy", a.id.value, a.name, a.basePath ~ " · " ~ cast(string) a.status, "", max(matchScore(term,
          a.name, a.id.value, a.title, a.description, a.targetEndpoint, a.tags.join(" ")), matchScore(term,
          a.basePath, a.id.value)));
    foreach (p; repos.apiProducts.findAll(t))
      hit("apiProduct", p.id.value, p.name, cast(string) p.status ~ " · " ~ p.apiProxyIds.join(", "), "",
        matchScore(term, p.name, p.id.value, p.title, p.description));
    foreach (q; repos.queues.findAll(t))
      hit("queue", q.id.value, q.name, cast(string) q.status ~ " · " ~ q.messageCount.to!string ~ " / "
          ~ q.maxMessages.to!string, "", matchScore(term, q.name, q.id.value, q.description));
    foreach (x; repos.subscriptions.findAll(t))
      hit("subscription", x.id.value, x.name, x.topicPattern ~ " → " ~ x.queueId, x.queueId, max(matchScore(term,
          x.name, x.id.value), matchScore(term, x.topicPattern, x.id.value)));
    foreach (p; repos.partners.findAll(t))
      hit("partner", p.id.value, p.name, cast(string) p.partnerType ~ " · " ~ cast(string) p.standard
          ~ (p.identifier.length ? " · " ~ p.identifier : ""), "", matchScore(term, p.name, p.id.value,
          p.description, p.identifier, p.contactName, p.contactEmail, p.agreements.join(" ")));
    foreach (m; repos.messages.findAll(t))
      if (m.correlationId.length)
        hit("message", m.id.value, m.correlationId, cast(string) m.status ~ " · " ~ m.flowId ~ " · "
            ~ isoTimeText(m.processedAt), m.flowId, matchScore(term, m.correlationId, m.id.value, m.error) * 3 / 4);
    foreach (w; repos.webhooks.findAll(t))
      hit("webhook", w.id.value, w.name, w.url, "", matchScore(term, w.name, w.id.value, w.description, w.url));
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
  assert(matchScore("order to cash", "Order to Cash", "x") == 100 && matchScore("ord", "Order to Cash", "x") == 80);
  assert(matchScore("cash", "Order to Cash", "x") == 60 && matchScore("o2c", "Order", "o2c-v1") == 40);
  assert(matchScore("s4hana", "x", "y", "S4HANA receiver") == 20 && matchScore("zzz", "x", "y") == 0);
}
