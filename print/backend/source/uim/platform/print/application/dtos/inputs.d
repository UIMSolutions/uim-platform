/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.print.application.dtos.inputs;

import uim.platform.print;

mixin(ShowModule!());

@safe:

struct QueueInput {
  string name;
  string description;
  string status = "active";
  string printerId;
  string location;
  string costCenter;
  string paperFormat = "A4";
  bool isDefault;
  int maxRetries = 3;
  int retentionDays = 7;
}

struct PrinterInput {
  string name;
  string description;
  string status = "unknown";
  string protocol = "ipp";
  string host;
  int port; /// 0 = default port of the protocol
  string queueName;
  string location;
  string model;
  string vendor;
  string[] supportedFormats;
  string[] supportedPaperFormats;
  bool colorCapable;
  bool duplexCapable;
  string clientId;
}

struct DocumentInput {
  string fileName;
  string mimeType; /// "" = from the format or the file name
  string format; /// "" = from the MIME type or the file name
  string description;
  string content; /// Base64
  string storageUri;
  string expiresAt; /// ISO date / date-time; "" = documentRetentionDays of the policy
}

struct ClientInput {
  string name;
  string description;
  string clientVersion;
  string hostName;
  string ipAddress;
  string osType;
  string osVersion;
}

struct TaskInput {
  string jobName;
  string queueId; /// "" = the default queue
  string documentId;
  string senderApplication;
  int copies = 1;
  string paperFormat; /// "" = the queue's paper format
  bool colorPrint;
  bool duplexPrint;
  string tray;
  int priority = 5;
}

struct RoleInput {
  string name;
  string description;
  string[] scopes;
}

/// Facts a print client reports with its heartbeat.
struct HeartbeatInput {
  string clientVersion;
  string hostName;
  string ipAddress;
  string osType;
  string osVersion;
  string status; /// "" | active | error
  string message;
}

/// Create a resource: an optional id ("" = generated) and the input.
struct CreateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput input;
}

/// Change a resource (PATCH semantics).
struct UpdateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput changes;
}

/// Upload a document and submit a task in one step.
struct PrintJobCommand {
  TenantId tenantId;
  Caller caller;
  DocumentInput document;
  Changes!TaskInput task; /// documentId is ignored
}

/// A create command with every member of the input set (tests, demo data).
CreateCommand!TInput createCommand(TInput)(TenantId t, Caller caller, string id, TInput input) {
  import std.traits : FieldNameTuple;

  CreateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.input.values = input;
  static foreach (name; FieldNameTuple!TInput)
    c.input.set(name);
  return c;
}

/// An update command changing the given members only.
UpdateCommand!TInput updateCommand(TInput)(TenantId t, Caller caller, string id, TInput values, string[] fields...) {
  UpdateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.changes.values = values;
  foreach (f; fields)
    c.changes.set(f);
  return c;
}
