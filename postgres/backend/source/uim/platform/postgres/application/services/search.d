/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): plans, instances, bindings,
/// database users, extensions, configurations, backup policies, maintenance
/// windows and — for administrators — users, roles and (in the provider
/// tenant) tenants. Case insensitive; exact and prefix matches of names rank
/// first. Password hashes are never searched.
module uim.platform.postgres.application.services.search;

import std.uni : toLower;
import uim.platform.postgres;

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
  protected PostgresRepositories repos;
  protected PostgresPolicy policy;

  this(PostgresRepositories repos, PostgresPolicy policy) {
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

    string[string] instances;
    foreach (i; repos.instances.findAll(t)) {
      instances[i.id.value] = i.name;
      hit("instance", i.id.value, i.name, "PostgreSQL " ~ cast(string) i.engineVersion ~ " · " ~ i.region ~ " · "
          ~ cast(string) i.status, matchScore(term, i.name, i.id.value, i.description, i.host, i.region, i.dbName,
          cast(string) i.hyperscaler), i.id.value);
    }
    string nameOf(ServiceInstanceId id) {
      return instances.get(id.value, id.value);
    }
    /// The hit of something in an instance: "<instance> · <facts>"
    void inInstance(string type, string id, string title, ServiceInstanceId instance, string facts, int score) {
      hit(type, id, title, nameOf(instance) ~ " · " ~ facts, score * 9 / 10, instance.value);
    }
    /// One per instance: found by the name of the instance, after the instance.
    void ofInstance(string type, string id, ServiceInstanceId instance, string facts, const string[] others...) {
      hit(type, id, nameOf(instance), facts, matchScore(term, nameOf(instance), id, others) * 7 / 10, instance.value);
    }

    foreach (b; repos.bindings.findAll(t))
      inInstance("binding", b.id.value, b.name, b.instanceId, b.appId ~ " · " ~ cast(string) b.status, matchScore(term,
          b.name, b.id.value, b.appId, b.username));
    foreach (u; repos.databaseUsers.findAll(t))
      inInstance("databaseUser", u.id.value, u.username, u.instanceId, u.roles.join(", ") ~ " · " ~ cast(string) u.status,
        matchScore(term, u.username, u.id.value, u.roles.join(" ")));
    foreach (x; repos.extensions.findAll(t))
      inInstance("extension", x.id.value, x.extensionName, x.instanceId, (x.extensionVersion.length ? x.extensionVersion
          ~ " · " : "") ~ cast(string) x.status, matchScore(term, x.extensionName, x.id.value, x.schema_));
    foreach (c; repos.configurations.findAll(t))
      ofInstance("configuration", c.id.value, c.instanceId, c.locale ~ " · " ~ c.maxConnections.to!string, c.locale,
        c.auditLogLevels.join(" "));
    foreach (b; repos.backupPolicies.findAll(t))
      ofInstance("backupPolicy", b.id.value, b.instanceId, (b.backupWindow.length ? b.backupWindow ~ " UTC · " : "")
          ~ cast(string) b.status, b.backupLocation, b.lastError);
    foreach (m; repos.maintenanceWindows.findAll(t))
      ofInstance("maintenanceWindow", m.id.value, m.instanceId, cast(string) m.dayOfWeek ~ " " ~ m.startHourUtc.to!string
          ~ ":00 UTC · " ~ cast(string) m.status, cast(string) m.dayOfWeek);
    foreach (p; repos.plans.findAll(t))
      hit("plan", p.id.value, p.name, cast(string) p.tier ~ " · " ~ p.memoryGb.to!string ~ " GB", matchScore(term, p.name,
          p.id.value, p.description) * 8 / 10);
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
