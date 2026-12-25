/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.application.services.audit;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Keeps the newest entries of every tenant.
class AuditTrail : IAuditTrail {
  protected IEntityRepository!AuditEntry repo;
  protected size_t maxEntries;

  this(IEntityRepository!AuditEntry repo, size_t maxEntries = 2000) {
    this.repo = repo;
    this.maxEntries = maxEntries;
  }

  void record(TenantId tenantId, string actor, string event, string subject, string detail = "", bool success = true) {
    if (tenantId.isNull)
      return;
    static string cut(string s, size_t n) {
      import std.range : take;

      return s.length <= n ? s : s.take(n).to!string;
    }

    auto e = AuditEntry(tenantId);
    e.actor = cut(actor, 64);
    e.event = cut(event, 80);
    e.subject = cut(subject, 120);
    e.detail = cut(detail, 400);
    e.success = success;
    repo.save(e);
    // trim in blocks, not with every entry
    auto count = repo.countByTenant(tenantId);
    if (count > maxEntries + maxEntries / 10)
      repo.remove(repo.findByTenant(tenantId).sort!((a, b) => a.createdAt < b.createdAt).array[0 .. count - maxEntries]);
  }
}

///
unittest {
  mixin(ShowTest!("AuditTrail"));

  auto repo = new EntityRepository!AuditEntry();
  auto trail = new AuditTrail(repo, 10);
  foreach (i; 0 .. 12)
    trail.record(TenantId("t1"), "ada", "event", i.to!string);
  assert(repo.countByTenant(TenantId("t1")) == 10);
  trail.record(TenantId.init, "ada", "event", "no tenant");
}
