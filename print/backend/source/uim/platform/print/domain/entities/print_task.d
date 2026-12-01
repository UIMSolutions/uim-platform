/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A print task (print job): one document to print in a queue, with print
/// options. Its status changes only through the life cycle of
/// domain.services.lifecycle (submit, fetch, report, retry, cancel).
module uim.platform.print.domain.entities.print_task;

import uim.platform.print;

mixin(ShowModule!());

@safe:

enum int minPriority = 1;
enum int maxPriority = 9;
enum int maxCopies = 999;

struct PrintTask {
  mixin TenantEntity!PrintTaskId;

  string jobName;
  PrintQueueId queueId;
  PrintDocumentId documentId;
  string senderApplication; /// the business application that sent it
  PrintTaskStatus status = PrintTaskStatus.pending;
  int copies = 1;
  string paperFormat;
  bool colorPrint;
  bool duplexPrint;
  string tray;
  int priority = 5; /// 1 (highest) … 9 (lowest); clients fetch by priority, then age
  string errorMessage;
  int retryCount;
  string clientId; /// the print client that fetched it
  long fetchedAt;
  long finishedAt; /// printed, failed or cancelled (std time)

  bool isOpen() const {
    return isOpenStatus(status);
  }

  void validate() const {
    requireId(id.value, "id");
    requireMaxLength(jobName, 200, "jobName");
    requireId(queueId.value, "queueId");
    requireId(documentId.value, "documentId");
    requireMaxLength(senderApplication, 200, "senderApplication");
    requireRange(copies, 1, maxCopies, "copies");
    requireMaxLength(paperFormat, 32, "paperFormat");
    requireMaxLength(tray, 32, "tray");
    requireRange(priority, minPriority, maxPriority, "priority");
    requireMaxLength(errorMessage, 2000, "errorMessage");
  }
}

/// Order in which print clients get tasks: priority, then age.
bool fetchOrder(const PrintTask a, const PrintTask b) {
  if (a.priority != b.priority)
    return a.priority < b.priority;
  return a.createdAt != b.createdAt ? a.createdAt < b.createdAt : a.id.value < b.id.value;
}

///
unittest {
  PrintTask t;
  t.id = PrintTaskId("t1");
  assert(failsWith(PrtErrorKind.invalid, () { t.validate(); }), "queue and document required");
  t.queueId = PrintQueueId("q");
  t.documentId = PrintDocumentId("d");
  t.validate();
  assert(t.isOpen);
  t.copies = 0;
  assert(failsWith(PrtErrorKind.invalid, () { t.validate(); }));
  PrintTask urgent = t, old = t;
  urgent.priority = 1;
  urgent.createdAt = 9;
  old.createdAt = 1;
  assert(fetchOrder(urgent, old) && !fetchOrder(old, urgent));
}
