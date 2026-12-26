/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The notification centre. It listens to the domain events, so the use cases do
/// not know about it, and keeps the newest entries of every tenant.
module uim.platform.kyma.application.services.notifications;

import std.range : take;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class NotificationService : INotificationService, IKymaEventPublisher {
  /// Entries kept per tenant.
  enum size_t capacity = 200;

  protected INotificationRepository repo;

  this(INotificationRepository repo) {
    this.repo = repo;
  }

  // ── events → notifications ─────────────────────────────────────────────

  /// Topics are "kyma.<type>.<verb>"; everything not listed is no news.
  void publish(string topic, Json payload) {
    auto parts = topic.split(".");
    if (parts.length != 3)
      return;
    auto type = parts[1];
    auto access = type == "user" || type == "tenant";

    KymaNotification n;
    switch (parts[2]) {
    case "settled":
      auto status = fieldString(payload, "status");
      n = draft(payload, "settled", type, [type, fieldString(payload, "name"), status]);
      n.severity = status == "error" || status == "failed" ? NotificationSeverity.error : NotificationSeverity.success;
      break;
    case "expired":
      n = draft(payload, "expired", "", [type, fieldString(payload, "name")]);
      n.severity = NotificationSeverity.warning;
      break;
    case "deleted":
      n = draft(payload, "deleted", "", [type, fieldString(payload, "name"), fieldString(payload, "actor")]);
      break;
    case "created", "locked", "suspended", "activated":
      if (!access)
        return;
      n = draft(payload, parts[2], type, [type, fieldString(payload, "name"), fieldString(payload, "actor")]);
      if (parts[2] == "locked" || parts[2] == "suspended")
        n.severity = NotificationSeverity.warning;
      break;
    default:
      return;
    }
    n.audience = type == "user" ? userAdminScope : type == "tenant" ? tenantAdminScope : viewerScope;
    notify(n);
  }

  protected static KymaNotification draft(Json payload, string kind, string type, string[] arguments) {
    auto n = KymaNotification(idOf!TenantId(fieldString(payload, "tenantId")));
    n.kind = kind;
    n.arguments = arguments;
    n.targetType = type;
    n.targetId = type.length > 0 ? fieldString(payload, "id") : "";
    auto actor = fieldString(payload, "actor");
    if (actor.length > 0)
      n.readBy = [actor]; // no news for the one who did it
    return n;
  }

  // ── INotificationService ───────────────────────────────────────────────

  void notify(KymaNotification n) {
    if (n.tenantId.isNull)
      return;
    auto existing = repo.findByTenant(n.tenantId);
    if (existing.length >= capacity)
      repo.remove(existing.sort!((a, b) => a.createdAt < b.createdAt).take(existing.length - capacity + 1).array);
    repo.save(n);
  }

  NotificationView[] list(KymaCaller caller) {
    return visible(caller).sort!((a, b) => a.createdAt > b.createdAt).map!((n) {
      NotificationView v;
      assignMatching(v, n);
      v.read = n.isReadBy(caller.userId);
      return v;
    }).array;
  }

  void markRead(KymaCaller caller, NotificationId id) {
    auto n = repo.findById(caller.tenantId, id);
    if (n.isNull || !caller.has(n.audience))
      throw new KymaNotFoundException("Notification not found");
    if (n.isReadBy(caller.userId))
      return;
    n.readBy ~= idText(caller.userId);
    repo.update(n);
  }

  void markAllRead(KymaCaller caller) {
    auto unread = visible(caller).filter!(n => !n.isReadBy(caller.userId)).array;
    if (unread.length == 0)
      return;
    foreach (ref n; unread)
      n.readBy ~= idText(caller.userId);
    repo.update(unread);
  }

  protected KymaNotification[] visible(KymaCaller caller) {
    return repo.findByTenant(caller.tenantId).filter!(n => caller.has(n.audience)).array;
  }
}

///
unittest {
  mixin(ShowTest!("NotificationService"));

  auto service = new NotificationService(new NotificationRepository());
  auto t = TenantId("t1");
  auto viewer = KymaCaller(t, UserId("eve"), [viewerScope]);
  auto admin = KymaCaller.system(t, UserId("ada"));

  auto event = parseJsonString(`{"tenantId": "t1", "id": "f1", "name": "hello", "status": "running"}`);
  service.publish("kyma.function.settled", event);
  service.publish("kyma.function.updated", event);
  service.publish("kyma.user.locked", parseJsonString(`{"tenantId": "t1", "id": "bob", "name": "Bob", "actor": "ada"}`));

  assert(service.list(viewer).length == 1, "access events are for user administrators");
  assert(service.list(admin).length == 2);
  assert(service.list(admin).filter!(n => n.kind == "locked").front.read, "own actions are read");
  assert(!service.list(viewer)[0].read);
  service.markRead(viewer, service.list(viewer)[0].id);
  assert(service.list(viewer)[0].read);
  assert(service.list(KymaCaller.system(TenantId("t2"))).length == 0, "tenants are isolated");

  foreach (_; 0 .. NotificationService.capacity + 5)
    service.publish("kyma.function.settled", event);
  assert(service.list(admin).length == NotificationService.capacity);
  service.markAllRead(admin);
  assert(service.list(admin).all!(n => n.read));
}
