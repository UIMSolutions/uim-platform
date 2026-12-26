/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): platforms, brokers, the
/// catalog, service instances and bindings (also by their labels), files and — for
/// administrators — users, roles and (in the provider tenant) tenants. Case
/// insensitive; exact and prefix matches of names rank first. Credentials
/// and password hashes are never searched.
module uim.platform.service_manager.application.services.search;

import uim.platform.service_manager;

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

/// Non-empty parts separated by " · ".
private string joined(const string[] parts...) {
  return parts.filter!(p => p.length > 0).join(" · ");
}

class SearchService : ISearch {
  protected ServiceManagerRepositories repos;
  protected ServiceManagerPolicy policy;

  this(ServiceManagerRepositories repos, ServiceManagerPolicy policy) {
    this.repos = repos;
    this.policy = policy;
  }

  SearchHit[] search(TenantId t, string text, size_t top, const Caller caller) {
    caller.require(readScope);
    auto term = text.strip.toLower;
    if (term.length == 0)
      return null;
    SearchHit[] hits;
    void hit(string type, string id, string title, string description, int score, string instanceId = "") {
      if (score > 0)
        hits ~= SearchHit(type, id, title, description, score, instanceId);
    }

    string[string] labels; // resource type:id → "key=value key"
    foreach (l; repos.labels.findAll(t))
      labels[cast(string) l.resourceType ~ ":" ~ l.resourceId] ~= " " ~ l.key ~ "=" ~ l.value;
    string labelsOf(ResourceType type, string id) {
      return labels.get(cast(string) type ~ ":" ~ id, "");
    }

    foreach (e; repos.platforms.findAll(t))
      hit("platform", e.id.value, e.name, joined(cast(string) e.type, e.region, cast(string) e.status), matchScore(term,
          e.name, e.id.value, e.description, e.region, labelsOf(ResourceType.platform, e.id.value)));
    foreach (e; repos.brokers.findAll(t))
      hit("broker", e.id.value, e.name, joined(e.brokerUrl, cast(string) e.status), matchScore(term, e.name, e.id.value,
          e.description, e.brokerUrl, labelsOf(ResourceType.serviceBroker, e.id.value)));
    string[string] offerings;
    foreach (e; repos.offerings.findAll(t)) {
      offerings[e.id.value] = e.name;
      hit("offering", e.id.value, e.name, joined(cast(string) e.category, cast(string) e.status), matchScore(term, e.name,
          e.id.value, e.description, e.tags.join(" "), labelsOf(ResourceType.serviceOffering, e.id.value)));
    }
    foreach (e; repos.plans.findAll(t))
      hit("plan", e.id.value, e.name, joined(offerings.get(e.offeringId.value, ""), cast(string) e.pricing), matchScore(term,
          e.name, e.id.value, e.description, labelsOf(ResourceType.servicePlan, e.id.value)) * 7 / 10);
    string[string] instances;
    foreach (e; repos.instances.findAll(t)) {
      instances[e.id.value] = e.name;
      hit("instance", e.id.value, e.name, joined(offerings.get(e.offeringId.value, ""), cast(string) e.status),
        matchScore(term, e.name, e.id.value, labelsOf(ResourceType.serviceInstance, e.id.value)), e.id.value);
    }
    foreach (e; repos.bindings.findAll(t))
      hit("binding", e.id.value, e.name, joined(instances.get(e.instanceId.value, ""), cast(string) e.status), matchScore(term,
          e.name, e.id.value, labelsOf(ResourceType.serviceBinding, e.id.value)) * 9 / 10, e.instanceId.value);
    foreach (e; repos.files.findAll(t))
      hit("file", e.id.value, e.path, joined(formatBytes(e.sizeBytes), e.description), matchScore(term, e.name, e.id.value,
          e.folder, e.description) * 9 / 10);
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
