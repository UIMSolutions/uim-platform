/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts) are passed in by the engine,
/// which computes them once per request. Password hashes, client token
/// hashes and document contents are never part of a row.
module uim.platform.print.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.print;

mixin(ShowModule!());

@safe:

/// ISO 8601 date-time (seconds, UTC) or null for 0.
Json isoTime(long stdTime) {
  auto text = isoTimeText(stdTime);
  return text.length > 0 ? Json(text) : Json(null);
}

Json texts(const string[] values) {
  auto a = Json.emptyArray;
  foreach (v; values)
    a ~= Json(v);
  return a;
}

/// Empty text → null (optional values and references).
Json textOrNull(string value) {
  return value.length > 0 ? Json(value) : Json(null);
}

private Json auditRow(E)(const E e) {
  auto j = Json.emptyObject;
  j["id"] = e.id.value;
  j["tenantId"] = e.tenantId.value;
  j["createdAt"] = isoTime(e.createdAt);
  j["createdBy"] = e.createdBy.value;
  j["updatedAt"] = isoTime(e.updatedAt);
  j["updatedBy"] = e.updatedBy.value;
  return j;
}

private void list(ref Json j, string name, const string[] values, string separator = ", ") {
  j[name] = texts(values);
  j[name ~ "Text"] = values.join(separator);
}

/// Task counts of a queue or document.
struct TaskCounts {
  long pending;
  long open;
  long total;
}

// ── printing ──────────────────────────────────────────────────────────────

Json queueRow(const PrintQueue q, string printerName, const TaskCounts c) {
  auto j = auditRow(q);
  j["name"] = q.name;
  j["description"] = q.description;
  j["status"] = cast(string) q.status;
  j["printerId"] = textOrNull(q.printerId.value);
  j["printerName"] = textOrNull(printerName);
  j["location"] = q.location;
  j["costCenter"] = q.costCenter;
  j["paperFormat"] = q.paperFormat;
  j["isDefault"] = q.isDefault;
  j["maxRetries"] = q.maxRetries;
  j["retentionDays"] = q.retentionDays;
  j["dispatching"] = q.dispatches;
  j["pendingTaskCount"] = c.pending;
  j["openTaskCount"] = c.open;
  j["taskCount"] = c.total;
  return j;
}

Json printerRow(const Printer p, string clientName, long queues) {
  auto j = auditRow(p);
  j["name"] = p.name;
  j["description"] = p.description;
  j["status"] = cast(string) p.status;
  j["protocol"] = cast(string) p.protocol;
  j["host"] = p.host;
  j["port"] = p.port;
  j["queueName"] = p.queueName;
  j["uri"] = textOrNull(p.uri);
  j["location"] = p.location;
  j["model"] = p.model;
  j["vendor"] = p.vendor;
  list(j, "supportedFormats", p.supportedFormats);
  list(j, "supportedPaperFormats", p.supportedPaperFormats);
  j["colorCapable"] = p.colorCapable;
  j["duplexCapable"] = p.duplexCapable;
  j["clientId"] = textOrNull(p.clientId.value);
  j["clientName"] = textOrNull(clientName);
  j["statusChangedAt"] = isoTime(p.statusChangedAt);
  j["queueCount"] = queues;
  return j;
}

Json documentRow(const PrintDocument d, const TaskCounts c, long now) {
  auto j = auditRow(d);
  j["fileName"] = d.fileName;
  j["mimeType"] = d.mimeType;
  j["format"] = cast(string) d.format;
  j["description"] = d.description;
  j["content"] = Json(null); // write-only (download: REST …/documents/{id}/content)
  j["storageUri"] = textOrNull(d.storageUri);
  j["sizeBytes"] = d.sizeBytes;
  j["checksum"] = textOrNull(d.checksum);
  j["expiresAt"] = isoTime(d.expiresAt);
  j["expired"] = d.isExpiredAt(now);
  j["hasContent"] = d.hasContent;
  j["openTaskCount"] = c.open;
  j["taskCount"] = c.total;
  return j;
}

Json clientRow(const PrintClient c, long printers, bool online) {
  auto j = auditRow(c);
  j["name"] = c.name;
  j["description"] = c.description;
  j["status"] = cast(string) c.status;
  j["clientVersion"] = c.clientVersion;
  j["hostName"] = c.hostName;
  j["ipAddress"] = c.ipAddress;
  j["osType"] = c.osType;
  j["osVersion"] = c.osVersion;
  j["lastSeenAt"] = isoTime(c.lastSeenAt);
  j["online"] = online;
  j["hasToken"] = c.hasToken;
  j["tokenIssuedAt"] = isoTime(c.tokenIssuedAt);
  j["printerCount"] = printers;
  return j;
}

/// Facts of a task derived from its queue and document.
struct TaskFacts {
  string queueName;
  string documentName;
  string format;
  string printerId;
  string printerName;
  int maxRetries;
}

Json taskRow(const PrintTask t, const TaskFacts f) {
  auto j = auditRow(t);
  j["jobName"] = t.jobName;
  j["queueId"] = t.queueId.value;
  j["queueName"] = textOrNull(f.queueName);
  j["documentId"] = t.documentId.value;
  j["documentName"] = textOrNull(f.documentName);
  j["format"] = textOrNull(f.format);
  j["senderApplication"] = t.senderApplication;
  j["status"] = cast(string) t.status;
  j["copies"] = t.copies;
  j["paperFormat"] = t.paperFormat;
  j["colorPrint"] = t.colorPrint;
  j["duplexPrint"] = t.duplexPrint;
  j["tray"] = t.tray;
  j["priority"] = t.priority;
  j["errorMessage"] = textOrNull(t.errorMessage);
  j["retryCount"] = t.retryCount;
  j["clientId"] = textOrNull(t.clientId);
  j["printerId"] = textOrNull(f.printerId);
  j["printerName"] = textOrNull(f.printerName);
  j["fetchedAt"] = isoTime(t.fetchedAt);
  j["finishedAt"] = isoTime(t.finishedAt);
  j["editable"] = t.status == PrintTaskStatus.pending;
  j["canRetry"] = t.status == PrintTaskStatus.failed && t.retryCount < f.maxRetries;
  return j;
}

// ── identity and access management ────────────────────────────────────────

Json userRow(const UserAccount u, const string[] scopes, long now) {
  auto j = auditRow(u);
  j["displayName"] = u.displayName;
  j["email"] = u.email;
  j["language"] = u.language;
  j["password"] = Json(null); // write-only
  list(j, "roles", u.roles);
  list(j, "scopes", scopes);
  j["locked"] = u.locked;
  j["temporarilyLocked"] = !u.locked && u.isLockedAt(now);
  j["failedLogins"] = u.failedLogins;
  j["lastLoginAt"] = isoTime(u.lastLoginAt);
  return j;
}

Json roleRow(const Role r, long users) {
  auto j = auditRow(r);
  j["name"] = r.name;
  j["description"] = r.description;
  list(j, "scopes", r.scopes);
  j["builtIn"] = r.builtIn;
  j["userCount"] = users;
  return j;
}

Json logEntryRow(const LogEntry e) {
  auto j = auditRow(e);
  j["category"] = cast(string) e.category;
  j["severity"] = cast(string) e.severity;
  j["eventType"] = e.eventType;
  j["subject"] = e.subject;
  j["actor"] = e.createdBy.value;
  j["message"] = e.message;
  j["details"] = e.details;
  return j;
}

Json statisticsRow(const PrtStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!PrtStatistics) {
    static if (name == "tenantId")
      j[name] = s.tenantId.value;
    else
      j[name] = __traits(getMember, s, name);
  }
  return j;
}

// ── print client protocol ─────────────────────────────────────────────────

/// What a print client gets for a fetched task.
Json clientJobJson(const ClientJob job, string contentUrl) {
  auto t = job.task;
  auto j = Json.emptyObject;
  j["id"] = t.id.value;
  j["jobName"] = t.jobName;
  j["status"] = cast(string) t.status;
  j["copies"] = t.copies;
  j["paperFormat"] = t.paperFormat;
  j["colorPrint"] = t.colorPrint;
  j["duplexPrint"] = t.duplexPrint;
  j["tray"] = t.tray;
  j["priority"] = t.priority;
  j["retryCount"] = t.retryCount;
  j["senderApplication"] = t.senderApplication;
  j["createdBy"] = t.createdBy.value;
  j["createdAt"] = isoTime(t.createdAt);
  auto d = job.document;
  auto doc = Json.emptyObject;
  doc["id"] = d.id.value;
  doc["fileName"] = d.fileName;
  doc["mimeType"] = d.mimeType;
  doc["format"] = cast(string) d.format;
  doc["sizeBytes"] = d.sizeBytes;
  doc["checksum"] = textOrNull(d.checksum);
  doc["storageUri"] = textOrNull(d.storageUri);
  doc["contentUrl"] = contentUrl;
  j["document"] = doc;
  auto p = job.printer;
  auto printer = Json.emptyObject;
  printer["id"] = p.id.value;
  printer["name"] = p.name;
  printer["protocol"] = cast(string) p.protocol;
  printer["host"] = p.host;
  printer["port"] = p.port;
  printer["queueName"] = p.queueName;
  printer["uri"] = textOrNull(p.uri);
  j["printer"] = printer;
  j["queue"] = Json(["id": Json(job.queue.id.value), "name": Json(job.queue.name)]);
  return j;
}

Json clientInfoJson(const PrintClient c) {
  auto j = Json.emptyObject;
  j["id"] = c.id.value;
  j["name"] = c.name;
  j["status"] = cast(string) c.status;
  j["lastSeenAt"] = isoTime(c.lastSeenAt);
  return j;
}

// ── results ───────────────────────────────────────────────────────────────

Json resultRow(R)(const R r) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!R)
    j[name] = __traits(getMember, r, name);
  return j;
}

///
unittest {
  UserAccount u;
  u.passwordHash = "pbkdf2-sha256$1$x$y";
  u.roles = ["Viewer"];
  auto ur = userRow(u, ["Read"], 0);
  assert(!ur.toString.canFind("pbkdf2") && ur["rolesText"].get!string == "Viewer" && ur["scopes"].length == 1);
  PrintDocument d;
  d.content = "aGVsbG8=";
  d.expiresAt = 5;
  auto dr = documentRow(d, TaskCounts.init, 10);
  assert(dr["content"].type == Json.Type.null_ && dr["hasContent"].get!bool && dr["expired"].get!bool);
  PrintClient c;
  c.tokenHash = "sha256:abc";
  assert(!clientRow(c, 0, false).toString.canFind("sha256:abc"));
  PrintTask t;
  t.status = PrintTaskStatus.failed;
  assert(taskRow(t, TaskFacts("", "", "", "", "", 3))["canRetry"].get!bool);
  assert(!taskRow(t, TaskFacts.init)["canRetry"].get!bool && !taskRow(t, TaskFacts.init)["editable"].get!bool);
  assert(resultRow(SeedResult(1, 2, 3, 4, 5))["tasks"].get!long == 5);
}
