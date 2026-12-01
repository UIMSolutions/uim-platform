/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the print service: queues, printers, documents, print
/// clients, print tasks, the print client protocol and the housekeeping.
module uim.platform.print.ports.usecases.printing;

import uim.platform.print;

mixin(ShowModule!());

@safe:

interface IManageQueues : IManageResource!(PrintQueue, PrintQueueId, QueueInput) {
  /// Pause, resume or deactivate a queue (Operate).
  PrintQueue setStatus(TenantId t, PrintQueueId id, string status, const Caller caller);
  /// The default queue of the tenant (isNull if there is none).
  PrintQueue defaultQueue(TenantId t);
}

interface IManagePrinters : IManageResource!(Printer, PrinterId, PrinterInput) {
  /// Set the availability of a printer (Operate).
  Printer setStatus(TenantId t, PrinterId id, string status, const Caller caller);
}

interface IManageDocuments : IManageResource!(PrintDocument, PrintDocumentId, DocumentInput) {
  /// The decoded content of a document (Read).
  DocumentContent content(TenantId t, PrintDocumentId id, const Caller caller);
}

interface IManageClients : IManageResource!(PrintClient, PrintClientId, ClientInput) {
  /// Issue a new client token (the old one stops working); shown once (Manage).
  ClientTokenResult issueToken(TenantId t, PrintClientId id, const Caller caller);
}

interface IManageTasks : IManageResource!(PrintTask, PrintTaskId, TaskInput) {
  /// Upload a document and submit a task for it in one step (Print).
  PrintTask print(PrintJobCommand c);
  /// Withdraw a task (owner with Print, others need Operate).
  PrintTask cancel(TenantId t, PrintTaskId id, const Caller caller);
  /// Put a failed task back into its queue (owner with Print, others need Operate).
  PrintTask retry(TenantId t, PrintTaskId id, const Caller caller);
  /// Set any allowed status, e.g. after printing manually (Operate).
  PrintTask setStatus(TenantId t, PrintTaskId id, string status, string errorMessage, const Caller caller);
}

/// The protocol of the print clients (authenticated by client token, not by
/// a user): heartbeat, fetch the tasks of their printers, download the
/// documents of fetched tasks and report the result.
interface IPrintClientProtocol {
  /// The client of a token "<clientId>.<secret>" (throws unauthorized).
  PrintClient authenticate(TenantId t, string token);
  PrintClient heartbeat(TenantId t, PrintClient client, HeartbeatInput input);
  /// Hand up to max pending tasks of dispatching queues routed to the
  /// client's printers to the client (status fetched).
  ClientJob[] fetch(TenantId t, PrintClient client, size_t max);
  /// processing | printed | failed | pending (release) for a task fetched by the client.
  PrintTask report(TenantId t, PrintClient client, PrintTaskId id, string status, string errorMessage);
  /// The content of a document of an open task fetched by the client.
  DocumentContent download(TenantId t, PrintClient client, PrintDocumentId id);
}

/// Periodic clean-up of a tenant.
interface IHousekeeping {
  /// Purge the audit log, finished tasks beyond the retention of their
  /// queue, expired documents without open tasks; mark silent clients inactive.
  HousekeepingResult run(TenantId t, UserId actor);
}
