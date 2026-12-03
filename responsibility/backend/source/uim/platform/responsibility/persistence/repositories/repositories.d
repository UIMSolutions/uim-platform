/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.responsibility.persistence.repositories.repositories;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("TeamCategory", "TeamCategory", "TeamCategoryId", "categories"));
mixin(repositoryClass("TeamType", "TeamType", "TeamTypeId", "teamTypes"));
mixin(repositoryClass("Team", "Team", "TeamId", "teams"));
mixin(repositoryClass("TeamMember", "TeamMember", "TeamMemberId", "members"));
mixin(repositoryClass("MemberFunction", "MemberFunction", "MemberFunctionId", "functions"));
mixin(repositoryClass("ResponsibilityContext", "ResponsibilityContext", "ResponsibilityContextId", "contexts"));
mixin(repositoryClass("ResponsibilityRule", "ResponsibilityRule", "ResponsibilityRuleId", "rules"));
mixin(repositoryClass("ResponsibilityDefinition", "ResponsibilityDefinition", "ResponsibilityDefinitionId", "definitions"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class DeterminationLogRepository : DocumentRepository!(DeterminationLog, DeterminationLogId), IDeterminationLogRepository {
  this(IDocumentStore store) {
    super(store, Collections.determinations);
  }

  size_t removeBefore(TenantId t, long cutoff) {
    return DocumentRepository!(DeterminationLog, DeterminationLogId).removeBefore(t, "createdAt", cutoff);
  }

  size_t countSince(TenantId t, long since, bool failedOnly = false) {
    size_t n;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "createdAt") >= since && (!failedOnly || textField(doc, "status") != cast(string) DeterminationStatus.success))
        n++;
    return n;
  }
}

class LogEntryRepository : DocumentRepository!(LogEntry, LogEntryId), ILogEntryRepository {
  this(IDocumentStore store) {
    super(store, Collections.logs);
  }

  size_t removeBefore(TenantId t, long cutoff) {
    return DocumentRepository!(LogEntry, LogEntryId).removeBefore(t, "createdAt", cutoff);
  }

  size_t countSince(TenantId t, long since, bool warningsOnly = false) {
    size_t n;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "createdAt") >= since && (!warningsOnly || textField(doc, "severity") != cast(string) LogSeverity.info))
        n++;
    return n;
  }
}

/// All repositories over one document store.
RspRepositories createRepositories(IDocumentStore store) {
  RspRepositories r;
  r.categories = new TeamCategoryRepository(store);
  r.teamTypes = new TeamTypeRepository(store);
  r.teams = new TeamRepository(store);
  r.members = new TeamMemberRepository(store);
  r.functions = new MemberFunctionRepository(store);
  r.contexts = new ResponsibilityContextRepository(store);
  r.rules = new ResponsibilityRuleRepository(store);
  r.definitions = new ResponsibilityDefinitionRepository(store);
  r.determinations = new DeterminationLogRepository(store);
  r.roles = new RoleRepository(store);
  r.users = new UserAccountRepository(store);
  r.logs = new LogEntryRepository(store);
  return r;
}

///
unittest {
  auto repos = createRepositories(new MemoryDocumentStore);
  auto t = TenantId("t");
  foreach (i, at; [10L, 20L, 30L]) {
    LogEntry e;
    e.id = LogEntryId("e" ~ i.to!string);
    e.tenantId = t;
    e.createdAt = at;
    e.eventType = "x";
    e.severity = i == 2 ? LogSeverity.warning : LogSeverity.info;
    repos.logs.save(e);
    DeterminationLog d;
    d.id = DeterminationLogId("d" ~ i.to!string);
    d.tenantId = t;
    d.createdAt = at;
    d.status = i == 0 ? DeterminationStatus.error_ : DeterminationStatus.success;
    repos.determinations.save(d);
  }
  assert(repos.logs.countSince(t, 20) == 2 && repos.logs.countSince(t, 0, true) == 1);
  assert(repos.logs.removeBefore(t, 25) == 2 && repos.logs.countAll(t) == 1);
  assert(repos.determinations.countSince(t, 0, true) == 1 && repos.determinations.removeBefore(t, 15) == 1);
  TeamMember m;
  m.id = TeamMemberId("m");
  m.tenantId = t;
  m.teamId = TeamId("ap");
  repos.members.save(m);
  assert(repos.members.findByReference(t, "teamId", "ap").length == 1);
  assert(repos.members.removeByReference(t, "teamId", "ap") == 1 && repos.members.countAll(t) == 0);
}
