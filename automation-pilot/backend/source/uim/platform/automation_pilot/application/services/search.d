/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): one term over the projects
/// (name, id, owner, repository, labels), templates, dev spaces, pipelines,
/// build jobs (commit, version), deployments (version, URL), service
/// bindings and Joule generations — and, for administrators, users, roles
/// and (in the provider tenant) tenants. Case insensitive; exact and prefix
/// matches of names rank first.
module uim.platform.automation_pilot.application.services.search;

import std.uni : toLower;
import uim.platform.automation_pilot;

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
  protected AplRepositories repos;
  protected AplPolicy policy;

  this(AplRepositories repos, AplPolicy policy) {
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

    string[string] projectNames;
    foreach (p; repos.projects.findAll(t)) {
      projectNames[p.id.value] = p.name;
      hit("project", p.id.value, p.name, cast(string) p.techStack ~ " · " ~ p.version_ ~ (p.description.length
          ? " · " ~ p.description : ""), "", matchScore(term, p.name, p.id.value, p.description, p.owner,
          p.repository, p.labels.join(" "), cast(string) p.techStack));
    }
    string project(ProjectId id) {
      return projectNames.get(id.value, id.value);
    }

    foreach (x; repos.templates.findAll(t))
      hit("template", x.id.value, x.name, cast(string) x.techStack ~ " · " ~ x.description, "", matchScore(term,
          x.name, x.id.value, x.description, cast(string) x.techStack));
    foreach (d; repos.devSpaces.findAll(t))
      hit("devSpace", d.id.value, d.name, d.owner ~ " · " ~ cast(string) d.kind ~ " · " ~ cast(string) d.status, "",
        matchScore(term, d.name, d.id.value, d.owner, d.extensions.join(" ")));
    string[string] pipelineNames;
    foreach (p; repos.pipelines.findAll(t)) {
      pipelineNames[p.id.value] = p.name;
      hit("pipeline", p.id.value, project(p.projectId) ~ " / " ~ p.name, p.branch ~ " · " ~ p.stages.join(" → "),
        p.projectId.value, max(matchScore(term, p.name, p.id.value, p.branch), matchScore(term,
          project(p.projectId), p.id.value) / 2));
    }
    foreach (j; repos.jobs.findAll(t))
      hit("job", j.id.value, project(j.projectId) ~ " #" ~ j.number.to!string, pipelineNames.get(j.pipelineId.value,
          "") ~ " · " ~ cast(string) j.status ~ " · " ~ j.version_, j.projectId.value, matchScore(term,
          j.commitId, j.id.value, j.version_, j.message, j.branch) / 2);
    foreach (d; repos.deployments.findAll(t))
      hit("deployment", d.id.value, project(d.projectId) ~ " " ~ d.version_, cast(string) d.landscape ~ " · "
        ~ cast(string) d.platform ~ " · " ~ cast(string) d.status, d.projectId.value, matchScore(term, d.version_,
          d.id.value, d.url, d.note) / 2);
    foreach (b; repos.bindings.findAll(t))
      hit("binding", b.id.value, b.instanceName, project(b.projectId) ~ " · " ~ cast(string) b.service ~ " · " ~ b.plan,
        b.projectId.value, matchScore(term, b.instanceName, b.id.value, cast(string) b.service, b.description));
    foreach (g; repos.generations.findAll(t))
      hit("generation", g.id.value, project(g.projectId) ~ " · " ~ cast(string) g.generationType, g.prompt,
        g.projectId.value, matchScore(term, g.entities, g.id.value, g.prompt, g.artifact) / 2);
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
  assert(matchScore("bookshop", "Bookshop", "x") == 100 && matchScore("book", "Bookshop", "x") == 80);
  assert(matchScore("shop", "Bookshop", "x") == 60 && matchScore("c12", "Checkout", "c12") == 40);
  assert(matchScore("team", "x", "y", "owned by team ops") == 20 && matchScore("zzz", "x", "y") == 0);
}
