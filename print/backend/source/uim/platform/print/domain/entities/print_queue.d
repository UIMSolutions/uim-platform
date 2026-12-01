/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A print queue: the address business applications send print tasks to
/// (SAP BTP Print Service style). It routes the tasks to one printer, whose
/// print client fetches them. One queue of a tenant can be the default.
module uim.platform.print.domain.entities.print_queue;

import uim.platform.print;

mixin(ShowModule!());

@safe:

struct PrintQueue {
  mixin TenantEntity!PrintQueueId;

  string name;
  string description;
  PrintQueueStatus status = PrintQueueStatus.active;
  PrinterId printerId; /// "" = not yet routed (tasks wait)
  string location;
  string costCenter;
  string paperFormat = "A4"; /// default of new tasks
  bool isDefault; /// tasks without queue go here
  int maxRetries = 3; /// a failed task can be retried this often
  int retentionDays = 7; /// finished tasks are removed afterwards

  /// New tasks are accepted (active or paused).
  bool acceptsTasks() const {
    return status != PrintQueueStatus.inactive;
  }

  /// Print clients get the tasks of this queue.
  bool dispatches() const {
    return status == PrintQueueStatus.active && !printerId.isNull;
  }

  void validate() const {
    requireId(id.value, "queueId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    requireMaxLength(description, 2000, "description");
    requireMaxLength(location, 200, "location");
    requireMaxLength(costCenter, 40, "costCenter");
    requireMaxLength(paperFormat, 32, "paperFormat");
    requireOptionalId(printerId.value, "printerId");
    requireRange(maxRetries, 0, 10, "maxRetries");
    requireRange(retentionDays, 1, 365, "retentionDays");
  }
}

///
unittest {
  PrintQueue q;
  q.id = PrintQueueId("office");
  assert(failsWith(PrtErrorKind.invalid, () { q.validate(); }), "name required");
  q.name = "Office";
  q.validate();
  assert(q.acceptsTasks && !q.dispatches, "no printer yet");
  q.printerId = PrinterId("p1");
  assert(q.dispatches);
  q.status = PrintQueueStatus.paused;
  assert(q.acceptsTasks && !q.dispatches);
  q.status = PrintQueueStatus.inactive;
  assert(!q.acceptsTasks);
  q.retentionDays = 0;
  assert(failsWith(PrtErrorKind.invalid, () { q.validate(); }));
}
