/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Outbound audit trail of the service (instance.created, broker.synced, login.failed,
/// user.created, …): written to the structured log and the persistent audit
/// log. Entries carry ids, states and field names — never credentials.
module uim.platform.service_manager.ports.messaging.audit;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

interface IAuditTrail {
  /// type: e.g. "instance.created"; actor: who; subject: the resource id.
  void record(string type, TenantId t, UserId actor, string subject, Json data) nothrow;
}

/// Discards all entries.
class NullAuditTrail : IAuditTrail {
  void record(string type, TenantId t, UserId actor, string subject, Json data) nothrow {
  }
}
