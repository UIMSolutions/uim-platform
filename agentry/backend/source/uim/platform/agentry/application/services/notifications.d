/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Turns domain events into notifications of the tenant's users. Kinds:
///   syncFailed, connectionFailed, transactionFailed, pushFailed,
///   deploymentFinished, deploymentFailed, deploymentRolledBack,
///   versionPublished, versionWithdrawn, definitionPublished,
///   deviceSuspended, deviceRemoved, userLocked, tenantSuspended, quotaReached
module uim.platform.agentry.application.services.notifications;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class NotificationCenter : INotifications, IAgentryEventPublisher {
  protected IEntityRepository!Notification repo;
  protected size_t maxEntries;
  /// Name of an object for a navigation target ("devices", id) → "Tech-01".
  protected string delegate(TenantId, string type, string id) @safe nameOf;

  this(IEntityRepository!Notification repo, string delegate(TenantId, string, string) @safe nameOf, size_t maxEntries = 200) {
    this.repo = repo;
    this.nameOf = nameOf;
    this.maxEntries = maxEntries;
  }

  // ── events → notifications ─────────────────────────────────────────────
  void publish(string topic, Json payload) {
    auto tenant = tenantIdOf(payload.fieldString("tenantId"));
    if (tenant.isNull)
      return;
    auto n = Notification(tenant);
    n.targetId = payload.fieldString("id");
    n.audience = readScope;
    n.detail = payload.fieldString("error");

    void kind(string kind, NotificationPriority priority, string type) {
      n.kind = kind;
      n.priority = priority;
      n.targetType = type;
    }

    switch (topic) {
    case AgentryTopics.syncFailed:
      kind("syncFailed", NotificationPriority.high, "syncs");
      break;
    case AgentryTopics.connectionTested:
      auto reachable = "reachable" in payload;
      if (reachable !is null && reachable.type == Json.Type.bool_ && reachable.get!bool)
        return;
      kind("connectionFailed", NotificationPriority.high, "connections");
      n.detail = payload.fieldString("message");
      break;
    case AgentryTopics.transactionFailed:
      kind("transactionFailed", NotificationPriority.high, "transactions");
      break;
    case AgentryTopics.pushFailed:
      kind("pushFailed", NotificationPriority.medium, "pushMessages");
      break;
    case AgentryTopics.deploymentFinished:
      if (payload.fieldString("status") == "failed")
        kind("deploymentFailed", NotificationPriority.high, "deployments");
      else
        kind("deploymentFinished", NotificationPriority.low, "deployments");
      break;
    case AgentryTopics.deploymentRolledBack:
      kind("deploymentRolledBack", NotificationPriority.medium, "deployments");
      break;
    case AgentryTopics.versionPublished:
      kind("versionPublished", NotificationPriority.low, "versions");
      break;
    case AgentryTopics.versionWithdrawn:
      kind("versionWithdrawn", NotificationPriority.medium, "versions");
      break;
    case AgentryTopics.definitionPublished:
      kind("definitionPublished", NotificationPriority.low, "definitions");
      break;
    case AgentryTopics.deviceStatusChanged:
      auto to = payload.fieldString("to");
      if (to != "suspended" && to != "removed")
        return;
      kind(to == "suspended" ? "deviceSuspended" : "deviceRemoved", NotificationPriority.medium, "devices");
      break;
    case AgentryTopics.userLocked:
      kind("userLocked", NotificationPriority.high, "users");
      n.audience = adminScope;
      break;
    case AgentryTopics.tenantSuspended:
      kind("tenantSuspended", NotificationPriority.medium, "tenants");
      n.audience = adminScope;
      break;
    case AgentryTopics.quotaReached:
      kind("quotaReached", NotificationPriority.medium, "");
      n.audience = adminScope;
      n.detail = payload.fieldString("detail");
      break;
    default:
      return;
    }
    n.subject = payload.fieldString("subject");
    if (n.subject.length == 0 && nameOf !is null)
      n.subject = nameOf(tenant, n.targetType, n.targetId);
    if (n.subject.length == 0)
      n.subject = n.targetId;

    // the same unread news again (e.g. repeated connection tests): replace it
    auto existing = repo.findByTenant(tenant);
    foreach (e; existing)
      if (e.kind == n.kind && e.targetId == n.targetId && e.subject == n.subject && e.readBy.length == 0)
        repo.remove(e);
    repo.save(n);
    auto count = repo.countByTenant(tenant);
    if (count > maxEntries)
      repo.remove(repo.findByTenant(tenant).sort!((a, b) => a.createdAt < b.createdAt).array[0 .. count - maxEntries]);
  }

  // ── INotifications ─────────────────────────────────────────────────────
  Notification[] list(TenantId tenantId, string userName, const string[] scopes) {
    return repo.findByTenant(tenantId).filter!(n => scopes.canFind(n.audience) && !n.dismissedBy.canFind(userName)).array
      .sort!((a, b) => a.createdAt > b.createdAt).array;
  }

  size_t markRead(TenantId tenantId, string userName, const string[] scopes, const string[] ids) {
    Notification[] changed;
    foreach (n; list(tenantId, userName, scopes))
      if (!n.readBy.canFind(userName) && (ids.length == 0 || ids.canFind(n.id.value))) {
        n.readBy = n.readBy ~ userName;
        changed ~= n;
      }
    if (changed.length)
      repo.update(changed);
    return changed.length;
  }

  bool dismiss(TenantId tenantId, string userName, const string[] scopes, string id) {
    foreach (n; list(tenantId, userName, scopes))
      if (n.id.value == id) {
        n.dismissedBy = n.dismissedBy ~ userName;
        repo.update(n);
        return true;
      }
    return false;
  }
}

///
unittest {
  mixin(ShowTest!("NotificationCenter"));

  auto center = new NotificationCenter(new EntityRepository!Notification(), (TenantId t, string type, string id) => "Tech-01", 5);
  auto t = TenantId("t1");
  auto event = Json.emptyObject.set("tenantId", "t1").set("id", "d1").set("to", "suspended");
  center.publish(AgentryTopics.deviceStatusChanged, event);
  center.publish(AgentryTopics.deviceStatusChanged, event); // replaces the unread one
  center.publish(AgentryTopics.userLocked, Json.emptyObject.set("tenantId", "t1").set("id", "eve"));
  center.publish(AgentryTopics.connectionTested, Json.emptyObject.set("tenantId", "t1").set("id", "c").set("reachable", true));

  assert(center.list(t, "ada", [readScope]).length == 1); // the locked user is for administrators
  assert(center.list(t, "root", knownScopes).length == 2);
  assert(center.list(TenantId("t2"), "ada", knownScopes).length == 0);
  auto n = center.list(t, "ada", [readScope])[0];
  assert(n.kind == "deviceSuspended" && n.subject == "Tech-01");

  assert(center.markRead(t, "ada", [readScope], []) == 1 && center.markRead(t, "ada", [readScope], []) == 0);
  assert(center.list(t, "root", knownScopes).count!(x => x.readBy.canFind("root")) == 0); // read state is per user
  assert(center.dismiss(t, "ada", [readScope], n.id.value) && center.list(t, "ada", [readScope]).length == 0);
  assert(center.list(t, "root", knownScopes).length == 2);
}
