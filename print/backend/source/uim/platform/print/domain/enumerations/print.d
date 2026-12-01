/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation.
module uim.platform.print.domain.enumerations.print;

import uim.platform.print;

mixin(ShowModule!());

@safe:

/// Operational state of a print queue.
///   active    accepts tasks, print clients fetch them
///   paused    accepts tasks, but they are held (not handed to clients)
///   inactive  switched off: no new tasks
enum PrintQueueStatus : string {
  active = "active",
  paused = "paused",
  inactive = "inactive"
}

/// Life cycle of a print task (see domain.services.lifecycle):
///   pending → fetched → processing → printed | failed;  failed → pending (retry);
///   pending | fetched | processing | failed → cancelled
enum PrintTaskStatus : string {
  pending = "pending", /// waiting in the queue
  fetched = "fetched", /// handed to a print client
  processing = "processing", /// the client prints
  printed = "printed", /// done
  failed = "failed", /// the client reported an error (can be retried)
  cancelled = "cancelled" /// withdrawn
}

/// Availability of a printer (set by operators or reported by clients).
enum PrinterStatus : string {
  online = "online",
  offline = "offline",
  error = "error",
  maintenance = "maintenance",
  unknown = "unknown"
}

/// How a print client talks to the printer.
enum PrinterProtocol : string {
  ipp = "ipp",
  ipps = "ipps",
  lpd = "lpd",
  rawSocket = "raw-socket", /// JetDirect / port 9100
  cups = "cups",
  usb = "usb",
  virtual_ = "virtual" /// no device (PDF archive, tests)
}

/// Data format of a print document.
enum DocumentFormat : string {
  pdf = "pdf",
  postscript = "postscript",
  pcl = "pcl",
  zpl = "zpl", /// Zebra label printers
  png = "png",
  jpeg = "jpeg",
  tiff = "tiff",
  text = "text",
  html = "html",
  raw = "raw"
}

/// Connectivity of a print client (agent next to the printers).
enum PrintClientStatus : string {
  registered = "registered", /// known, no token or never connected
  active = "active", /// sent a heartbeat recently
  inactive = "inactive", /// silent for longer than clientTimeoutSeconds
  error = "error" /// reported a problem
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens
  administration = "administration", /// users, roles, log purge
  configuration = "configuration", /// queues, printers, print clients
  printing = "printing", /// documents and print tasks
  client = "client", /// print client protocol (heartbeat, fetch, status reports)
  system = "system" /// start, demo content, housekeeping
}

/// Paper formats offered by the UI (others may be used).
enum string[] knownPaperFormats = ["A4", "A3", "A5", "Letter", "Legal", "Label-4x6", "Label-2x1"];
