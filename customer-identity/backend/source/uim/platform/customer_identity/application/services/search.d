/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): one term over the catalogs,
/// commands (name, id, labels, step names), input sets, executions (id,
/// command, note, message), schedules, triggers (event type) and service
/// accounts — and, for administrators, users, roles and (in the provider
/// tenant) tenants. Case insensitive; exact and prefix
/// matches of names rank first.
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

    string[string] commandNames;
    foreach (c; repos.commands.findAll(t))
      commandNames[c.id.value] = c.name;
    string command(string id) {
      return commandNames.get(id, id);
    }

    foreach (c; repos.catalogs.findAll(t))
      hit("catalog", c.id.value, c.name, c.version_ ~ (c.description.length ? " · " ~ c.description : ""), "",
        matchScore(term, c.name, c.id.value, c.description, c.labels.join(" ")));
    foreach (c; repos.commands.findAll(t)) {
      string stepNames;
      try
        stepNames = c.definition.steps.map!(x => x.name).join(" ");
      catch (CustomerIdentityException) {
      }
      hit("command", c.id.value, c.name, c.catalogId ~ " · " ~ c.version_ ~ (c.description.length ? " · "
          ~ c.description : ""), c.catalogId, matchScore(term, c.name, c.id.value, c.description, c.labels.join(" "),
          stepNames));
    }
    foreach (x; repos.inputSets.findAll(t))
      hit("inputSet", x.id.value, x.name, command(x.commandId), x.commandId, matchScore(term, x.name, x.id.value,
          x.description, x.commandId));
    foreach (e; repos.executions.findAll(t))
      hit("execution", e.id.value, command(e.commandId.value) ~ " · " ~ isoTimeText(e.startedAt),
        cast(string) e.status ~ " · " ~ e.createdBy.value ~ (e.message.length ? " · " ~ e.message : ""),
        e.commandId.value, matchScore(term, e.id.value, e.id.value, e.note, e.message) / 2);
    foreach (x; repos.schedules.findAll(t))
      hit("schedule", x.id.value, x.name, command(x.commandId) ~ " · " ~ (x.kind == ScheduleKind.recurring ? x.cron
          : isoTimeText(x.runAt)), x.commandId, matchScore(term, x.name, x.id.value, x.description, x.commandId));
    foreach (x; repos.triggers.findAll(t))
      hit("trigger", x.id.value, x.name, x.eventType ~ " → " ~ command(x.commandId), x.commandId, matchScore(term,
          x.name, x.id.value, x.description, x.eventType, x.commandId));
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
  assert(matchScore("restart app", "Restart App", "x") == 100 && matchScore("rest", "Restart App", "x") == 80);
  assert(matchScore("app", "Restart App", "x") == 60 && matchScore("c12", "Checkout", "c12") == 40);
  assert(matchScore("team", "x", "y", "owned by team ops") == 20 && matchScore("zzz", "x", "y") == 0);
}
