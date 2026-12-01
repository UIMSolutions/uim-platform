/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: submitting and printing
/// through the print client protocol, capabilities and business rules,
/// ownership (Print / Operate), the built-in login, the OData engine with
/// scope enforcement, German messages, housekeeping and every storage
/// backend (MongoDB only with PRINT_TEST_MONGO_URI).
module print_flows;

import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.uuid : randomUUID;
import uim.platform.print;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";
private enum string hello = "aGVsbG8="; // "hello"

/// A container over the storage with the built-in login (fast hashing).
private PrtContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new PrtContainer(loadPrtConfig(o, "/nonexistent"), storage, clock !is null ? clock : new ManualClock(nowStdTime()));
  c.audit.log = false;
  c.bootstrapTenant("t");
  return c;
}

private TenantId t() {
  return TenantId("t");
}

private Caller as(string user, string[] scopes...) {
  return Caller.withScopes(user, normalizeScopes(scopes));
}

/// client "agent", printers "laser" (color, duplex, pdf+text) and "zebra" (zpl only), queues "office" → laser, "labels" → zebra.
private void setUp(PrtContainer c) {
  auto system = Caller.system;
  ClientInput client;
  client.name = "Agent";
  c.ports.clients.create(createCommand(t, system, "agent", client));
  PrinterInput laser;
  laser.name = "Laser";
  laser.host = "laser.local";
  laser.supportedFormats = ["pdf", "text"];
  laser.colorCapable = true;
  laser.duplexCapable = true;
  laser.status = "online";
  laser.clientId = "agent";
  c.ports.printers.create(createCommand(t, system, "laser", laser));
  PrinterInput zebra;
  zebra.name = "Zebra";
  zebra.protocol = "raw-socket";
  zebra.host = "zebra.local";
  zebra.supportedFormats = ["zpl"];
  zebra.clientId = "agent";
  c.ports.printers.create(createCommand(t, system, "zebra", zebra));
  QueueInput office;
  office.name = "Office";
  office.printerId = "laser";
  office.maxRetries = 1;
  c.ports.queues.create(createCommand(t, system, "office", office));
  QueueInput labels;
  labels.name = "Labels";
  labels.printerId = "zebra";
  c.ports.queues.create(createCommand(t, system, "labels", labels));
}

private PrintDocument upload(PrtContainer c, Caller caller, string fileName = "a.txt", string content = hello) {
  DocumentInput i;
  i.fileName = fileName;
  i.content = content;
  return c.ports.documents.create(createCommand(t, caller, "", i));
}

private PrintTask submit(PrtContainer c, Caller caller, string queue, string documentId, int priority = 5,
  bool color = false) {
  TaskInput i;
  i.queueId = queue;
  i.documentId = documentId;
  i.priority = priority;
  i.colorPrint = color;
  return c.ports.tasks.create(createCommand(t, caller, "", i));
}

/// The print flow on any storage: submit → fetch (client) → report → statistics.
private void printFlow(PrtContainer c) {
  setUp(c);
  auto user = as("ada", "Print");
  auto doc = upload(c, user);
  assert(doc.sizeBytes == 5 && doc.format == DocumentFormat.text && doc.mimeType == "text/plain" && doc.expiresAt > 0);
  auto low = submit(c, user, "", doc.id.value, 7); // "" = default queue (the first one: office)
  auto urgent = submit(c, user, "office", doc.id.value, 1);
  assert(low.queueId.value == "office" && low.jobName == "a.txt" && low.paperFormat == "A4");

  auto issued = c.ports.clients.issueToken(t, PrintClientId("agent"), Caller.system);
  assert(issued.token.startsWith("agent."));
  auto client = c.ports.clientProtocol.authenticate(t, issued.token);
  assert(failsWith(PrtErrorKind.unauthorized, () { c.ports.clientProtocol.authenticate(t, issued.token ~ "x"); }));
  assert(failsWith(PrtErrorKind.unauthorized, () { c.ports.clientProtocol.authenticate(t, "nonsense"); }));
  HeartbeatInput hb;
  hb.clientVersion = "1.0";
  client = c.ports.clientProtocol.heartbeat(t, client, hb);
  assert(client.status == PrintClientStatus.active && client.clientVersion == "1.0");

  auto jobs = c.ports.clientProtocol.fetch(t, client, 10);
  assert(jobs.length == 2 && jobs[0].task.id == urgent.id, "priority first");
  assert(jobs[0].document.content.length == 0 && jobs[0].printer.id.value == "laser");
  assert(c.ports.clientProtocol.fetch(t, client, 10).length == 0, "fetched tasks are not handed out twice");
  auto content = c.ports.clientProtocol.download(t, client, doc.id);
  assert(content.bytes == cast(const(ubyte)[]) "hello");

  c.ports.clientProtocol.report(t, client, urgent.id, "processing", "");
  auto printed = c.ports.clientProtocol.report(t, client, urgent.id, "printed", "");
  assert(printed.status == PrintTaskStatus.printed && printed.finishedAt > 0);
  auto failed = c.ports.clientProtocol.report(t, client, low.id, "failed", "paper jam");
  assert(failed.errorMessage == "paper jam");
  assert(failsWith(PrtErrorKind.ruleViolation, () { c.ports.clientProtocol.report(t, client, low.id, "printed", ""); }));

  auto s = c.ports.statistics.compute(t);
  assert(s.queues == 2 && s.printers == 2 && s.printedTasks == 1 && s.failedTasks == 1 && s.documents == 1);
  assert(s.activeClients == 1 && s.documentBytes == 5 && s.printedLast24h == 1);
}

unittest {
  printFlow(newContainer());
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-prt-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  printFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  printFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  assert(other.ports.tasks.list(t, Caller.system).length == 2);
  assert(other.ports.documents.list(t, Caller.system)[0].content == hello);

  auto mongoUri = () @trusted { return environment.get("PRINT_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_print_test_" ~ randomUUID.toString[0 .. 8];
    printFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Business rules of submitting, the life cycle and deleting.
unittest {
  auto c = newContainer();
  setUp(c);
  auto system = Caller.system;
  auto text = upload(c, system);
  auto label = upload(c, system, "label.zpl", "XlhBXlha");
  assert(label.format == DocumentFormat.zpl);
  // capabilities of the queue's printer
  assert(failsWith(PrtErrorKind.ruleViolation, () { submit(c, system, "labels", text.id.value); }), "zebra: zpl only");
  assert(failsWith(PrtErrorKind.ruleViolation, () { submit(c, system, "labels", label.id.value, 5, true); }), "no color");
  submit(c, system, "labels", label.id.value);
  // inactive queues take nothing, paused queues hold their tasks
  c.ports.queues.setStatus(t, PrintQueueId("labels"), "inactive", system);
  assert(failsWith(PrtErrorKind.ruleViolation, () { submit(c, system, "labels", label.id.value); }));
  c.ports.queues.setStatus(t, PrintQueueId("office"), "paused", system);
  auto held = submit(c, system, "office", text.id.value);
  auto client = c.ports.clients.get(t, PrintClientId("agent"), system);
  assert(c.ports.clientProtocol.fetch(t, client, 0).length == 0, "paused / inactive queues are not dispatched");
  c.ports.queues.setStatus(t, PrintQueueId("office"), "active", system);
  auto jobs = c.ports.clientProtocol.fetch(t, client, 0);
  assert(jobs.length == 1 && jobs[0].task.id == held.id);
  // only pending tasks can be changed; in-progress tasks cannot be deleted
  assert(failsWith(PrtErrorKind.ruleViolation, () {
      c.ports.tasks.update(updateCommand(t, system, held.id.value, TaskInput(), "copies"));
    }));
  assert(failsWith(PrtErrorKind.ruleViolation, () { c.ports.tasks.remove(t, held.id, system); }));
  // retry limit (office: maxRetries 1)
  c.ports.clientProtocol.report(t, client, held.id, "failed", "offline");
  c.ports.tasks.retry(t, held.id, system);
  c.ports.tasks.setStatus(t, held.id, "fetched", "", system);
  c.ports.tasks.setStatus(t, held.id, "failed", "again", system);
  assert(failsWith(PrtErrorKind.ruleViolation, () { c.ports.tasks.retry(t, held.id, system); }), "retry limit");
  // references block deleting
  auto open = submit(c, system, "office", text.id.value);
  assert(failsWith(PrtErrorKind.ruleViolation, () { c.ports.queues.remove(t, PrintQueueId("office"), system); }));
  assert(failsWith(PrtErrorKind.ruleViolation, () { c.ports.documents.remove(t, text.id, system); }));
  assert(failsWith(PrtErrorKind.ruleViolation, () { c.ports.printers.remove(t, PrinterId("laser"), system); }));
  assert(failsWith(PrtErrorKind.ruleViolation, () { c.ports.clients.remove(t, PrintClientId("agent"), system); }));
  c.ports.tasks.cancel(t, open.id, system);
  c.ports.queues.remove(t, PrintQueueId("office"), system); // finished tasks go with it
  assert(c.ports.tasks.list(t, system).all!(x => x.queueId.value != "office"));
  // documents: content checks
  assert(failsWith(PrtErrorKind.invalid, () { upload(c, system, "x.pdf", "%%%"); }));
  assert(failsWith(PrtErrorKind.invalid, () { upload(c, system, "x.pdf", ""); }), "content or storage URI");
  assert(failsWith(PrtErrorKind.invalid, () {
      c.ports.documents.update(updateCommand(t, system, text.id.value, DocumentInput("other.txt"), "fileName"));
    }), "immutable");
  // one default queue
  QueueInput q;
  q.name = "New default";
  q.isDefault = true;
  c.ports.queues.create(createCommand(t, system, "new", q));
  assert(c.ports.queues.list(t, system).count!(x => x.isDefault) == 1 && c.ports.queues.defaultQueue(t).id.value == "new");
}

/// Ownership: Print users act on their own tasks and documents, Operate / Manage on all.
unittest {
  auto c = newContainer();
  setUp(c);
  auto ada = as("ada", "Print");
  auto bob = as("bob", "Print");
  auto op = as("olga", "Operate");
  auto viewer = as("vic", "Read");
  auto doc = upload(c, ada);
  auto task = submit(c, ada, "office", doc.id.value);
  assert(failsWith(PrtErrorKind.forbidden, () { c.ports.tasks.cancel(t, task.id, bob); }));
  assert(failsWith(PrtErrorKind.forbidden, () { c.ports.tasks.cancel(t, task.id, viewer); }));
  assert(failsWith(PrtErrorKind.forbidden, () { c.ports.documents.remove(t, doc.id, bob); }));
  assert(failsWith(PrtErrorKind.forbidden, () { upload(c, viewer); }));
  assert(failsWith(PrtErrorKind.forbidden, () { c.ports.tasks.setStatus(t, task.id, "cancelled", "", ada); }));
  assert(failsWith(PrtErrorKind.forbidden, () { c.ports.queues.setStatus(t, PrintQueueId("office"), "paused", ada); }));
  c.ports.queues.setStatus(t, PrintQueueId("office"), "paused", op);
  assert(failsWith(PrtErrorKind.forbidden, () {
      QueueInput q;
      q.name = "x";
      c.ports.queues.create(createCommand(t, op, "x", q));
    }), "queues need Manage");
  auto mine = submit(c, ada, "office", doc.id.value);
  c.ports.tasks.cancel(t, mine.id, ada);
  c.ports.tasks.cancel(t, task.id, op);
  assert(c.ports.tasks.get(t, task.id, viewer).status == PrintTaskStatus.cancelled);
  // one step: document + task, a failing task leaves no orphan document
  PrintJobCommand job;
  job.tenantId = t;
  job.caller = bob;
  job.document = DocumentInput("job.txt", "", "", "", hello);
  job.task.values.queueId = "labels"; // zpl only → refused
  job.task.set("queueId");
  auto before = c.ports.documents.list(t, Caller.system).length;
  assert(failsWith(PrtErrorKind.ruleViolation, () { c.ports.tasks.print(job); }));
  assert(c.ports.documents.list(t, Caller.system).length == before);
  job.task.values.queueId = "office";
  auto printed = c.ports.tasks.print(job);
  assert(printed.createdBy.value == "bob" && c.ports.documents.list(t, Caller.system).length == before + 1);
}

/// The built-in login: users, roles, tokens, locks and the last administrator.
unittest {
  auto c = newContainer();
  assert(c.ports.users.ensureAdministrator(t, "admin", "admin password 1"));
  assert(!c.ports.users.ensureAdministrator(t, "admin2", "admin password 2"), "only once");
  CreateUserRequest r;
  r.tenantId = t;
  r.actor = UserId("admin");
  r.id = "olga";
  r.password = "operator password";
  r.roles = ["Operator"];
  c.ports.users.createUser(r);
  r.id = "weak";
  r.password = "short";
  assert(failsWith(PrtErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "olga";
  login.password = "operator password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Print", "Operate"]);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "olga" && ctx.hasScope("Operate"));

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(PrtErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "operator password";
  assert(failsWith(PrtErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  c.ports.users.unlockUser(t, UserAccountId("olga"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(PrtErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("olga");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(PrtErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(PrtErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Operator"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  setUp(c);
  RequestContext viewer;
  viewer.tenantId = "t";
  viewer.userId = "vic";
  viewer.scopes = ["Read"];
  viewer.authenticated = true;

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto job = Json(["fileName": Json("hello.txt"), "content": Json(hello), "queueId": Json("office"), "copies": Json(2)]);
  assert(status(() { c.engine.invoke(viewer, "SubmitPrintJob", job); }) == 403);
  RequestContext user = viewer;
  user.userId = "ada";
  user.scopes = ["Read", "Print"];
  auto row = c.engine.invoke(user, "SubmitPrintJob", job);
  assert(row["status"].get!string == "pending" && row["copies"].get!long == 2 && row["documentName"].get!string == "hello.txt");
  assert(row["printerName"].get!string == "Laser" && row["editable"].get!bool);
  assert(status(() { c.engine.create(user, "Queues", Json(["id": Json("q"), "name": Json("Q")])); }) == 403);
  auto docs = c.engine.query(viewer, "Documents", ["$filter": "format eq 'text'"]);
  assert(docs.total == 1 && docs.rows[0]["content"].type == Json.Type.null_ && docs.rows[0]["openTaskCount"].get!long == 1);
  assert(status(() { c.engine.invoke(user, "IssueClientToken", Json(["id": Json("agent")])); }) == 403);
  RequestContext manager = viewer;
  manager.userId = "max";
  manager.scopes = ["Read", "Print", "Operate", "Manage"];
  auto token = c.engine.invoke(manager, "IssueClientToken", Json(["id": Json("agent")]));
  assert(token["token"].get!string.startsWith("agent."));

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.invoke(viewer, "SubmitPrintJob", job);
    assert(false);
  } catch (EntitySetException e)
    assert(e.msg == "Fehlende Berechtigung (Scope) 'Print'", e.msg);
  try {
    c.engine.read(viewer, "Queues", "nope");
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 404 && e.msg == "Druckwarteschlange 'nope' wurde nicht gefunden", e.msg);
  try {
    c.engine.invoke(user, "SubmitPrintJob", Json(["fileName": Json("x.zpl"), "content": Json("XlhB"), "queueId": Json("office")]));
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 422 && e.msg == "Drucker 'laser' unterstützt das Format 'zpl' nicht", e.msg);
}

/// Housekeeping: retention of finished tasks and expired documents, silent clients.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  setUp(c);
  auto system = Caller.system;
  auto doc = upload(c, system);
  auto keep = upload(c, system, "keep.txt");
  auto done = submit(c, system, "office", doc.id.value);
  c.ports.tasks.cancel(t, done.id, system);
  auto open = submit(c, system, "office", keep.id.value);
  auto client = c.ports.clients.get(t, PrintClientId("agent"), system);
  c.ports.clientProtocol.heartbeat(t, client, HeartbeatInput.init);

  clock.advance(31 * 86_400); // documents expire after 30 days, tasks after 7, the client after 5 minutes
  assert(failsWith(PrtErrorKind.ruleViolation, () { submit(c, system, "office", doc.id.value); }), "expired");
  auto r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.tasks == 1 && r.documents == 1 && r.clients == 1, resultRow(r).toString);
  assert(c.ports.tasks.get(t, open.id, system).isOpen, "open tasks stay");
  assert(c.ports.documents.list(t, system).length == 1, "the document of an open task stays");
  assert(c.ports.clients.get(t, PrintClientId("agent"), system).status == PrintClientStatus.inactive);
}

/// Demo content and the capabilities.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("admin"));
  assert(r.queues == 3 && r.printers == 3 && r.clients == 1 && r.documents == 3 && r.tasks == 7);
  assert(failsWith(PrtErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("admin")); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.printedTasks == 2 && s.failedTasks == 1 && s.cancelledTasks == 1 && s.pendingTasks == 3 && s.pausedQueues == 1);
  auto caps = capabilitiesJson("memory", "jwt", PrtPolicy.init);
  assert(caps["protocols"].length == 7 && caps["builtInRoles"].length == 5);
}
