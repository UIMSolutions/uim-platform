/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): one term over brokers,
/// queues, topics, subscriptions, schemas (with their content), applications,
/// bridges and messages (id, correlation id, topic; not the payload, which
/// may be confidential) — and, for administrators, users, roles and (in
/// the provider tenant) tenants. Case insensitive; exact and prefix matches
/// of names rank first. Password hashes are never searched.
module uim.platform.event_mesh.application.services.search;

import std.uni : toLower;
import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

/// Most hits of one search.
enum size_t maxSearchHits = 50;
/// Most messages among them.
enum size_t maxMessageHits = 10;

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
  protected EventMeshRepositories repos;
  protected EventMeshPolicy policy;

  this(EventMeshRepositories repos, EventMeshPolicy policy) {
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

    string[string] brokers;
    foreach (b; repos.brokers.findAll(t)) {
      brokers[b.id.value] = b.name;
      hit("broker", b.id.value, b.name, joined(cast(string) b.status, b.region), matchScore(term, b.name, b.id.value,
          b.description, b.region, b.msgVpnName, cast(string) b.cloudProvider, cast(string) b.status));
    }
    string brokerName(BrokerServiceId id) {
      return brokers.get(id.value, id.value);
    }

    foreach (q; repos.queues.findAll(t))
      hit("queue", q.id.value, q.name, joined(brokerName(q.brokerServiceId), q.description),
        matchScore(term, q.name, q.id.value, q.description, q.owner));
    foreach (e; repos.topics.findAll(t))
      hit("topic", e.id.value, e.name, joined(brokerName(e.brokerServiceId), e.topicString),
        matchScore(term, e.name, e.id.value, e.topicString, e.description));
    foreach (e; repos.subscriptions.findAll(t))
      hit("subscription", e.id.value, e.name, joined(brokerName(e.brokerServiceId), e.topicFilter),
        matchScore(term, e.name, e.id.value, e.topicFilter, e.description));
    foreach (e; repos.schemas.findAll(t))
      hit("schema", e.id.value, e.name, joined(e.version_, cast(string) e.status),
        max(matchScore(term, e.name, e.id.value, e.description, cast(string) e.format),
          e.schemaContent.toLower.canFind(term) ? 10 : 0));
    foreach (e; repos.applications.findAll(t))
      hit("application", e.id.value, e.name, joined(brokerName(e.brokerServiceId), cast(string) e.applicationType),
        matchScore(term, e.name, e.id.value, e.description, e.clientUsername));
    foreach (e; repos.bridges.findAll(t))
      hit("bridge", e.id.value, e.name, brokerName(e.sourceServiceId) ~ " → " ~ brokerName(e.targetServiceId),
        matchScore(term, e.name, e.id.value, e.description, e.remoteAddress));
    size_t messageHits; // the newest ones
    foreach_reverse (m; repos.messages.findAll(t)) {
      auto score = matchScore(term, m.correlationId, m.id.value, m.topicString, m.publicationId) / 2;
      if (score == 0)
        continue;
      hit("message", m.id.value, m.topicString.length ? m.topicString : m.id.value,
        joined(cast(string) m.status, isoTimeText(m.publishedAt)), score);
      if (++messageHits >= maxMessageHits)
        break;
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
  assert(matchScore("orders", "Orders", "x") == 100 && matchScore("ord", "Orders", "x") == 80);
  assert(matchScore("ders", "Orders", "x") == 60 && matchScore("p1", "Z", "p1") == 40);
  assert(matchScore("created", "x", "y", "eu", "orders/Created") == 20 && matchScore("zzz", "x", "y") == 0);
  assert(joined("a", "", "b") == "a · b");
}
