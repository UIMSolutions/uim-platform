/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the token, content, client protocol, housekeeping and demo operations.
module uim.platform.print.application.dtos.results;

import uim.platform.print;

mixin(ShowModule!());

@safe:

/// A newly issued print client token (shown once).
struct ClientTokenResult {
  string clientId;
  string token;
}

/// The decoded content of a document.
struct DocumentContent {
  string documentId;
  string fileName;
  string mimeType;
  ubyte[] bytes;
  string storageUri; /// set instead of bytes for external documents
}

/// A task handed to a print client, with what it needs to print it.
struct ClientJob {
  PrintTask task;
  PrintDocument document; /// without content (download it separately)
  Printer printer;
  PrintQueue queue;
}

struct PurgeResult {
  long entries;
}

struct HousekeepingResult {
  long logEntries;
  long tasks;
  long documents;
  long clients;
}

struct SeedResult {
  long queues;
  long printers;
  long clients;
  long documents;
  long tasks;
}
