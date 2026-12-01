/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.print.ports.repositories.repositories;

import uim.platform.print;

mixin(ShowModule!());

@safe:

interface IPrintQueueRepository : IPrtRepository!(PrintQueue, PrintQueueId) {
}

interface IPrinterRepository : IPrtRepository!(Printer, PrinterId) {
}

interface IPrintDocumentRepository : IPrtRepository!(PrintDocument, PrintDocumentId) {
}

interface IPrintClientRepository : IPrtRepository!(PrintClient, PrintClientId) {
}

interface IPrintTaskRepository : IPrtRepository!(PrintTask, PrintTaskId) {
}

interface IRoleRepository : IPrtRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IPrtRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IPrtRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
}

/// All repositories (passed to the interactors as one bundle).
struct PrtRepositories {
  IPrintQueueRepository queues;
  IPrinterRepository printers;
  IPrintDocumentRepository documents;
  IPrintClientRepository clients;
  IPrintTaskRepository tasks;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
