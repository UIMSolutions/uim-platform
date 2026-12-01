/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant: a print client, three printers (office
/// laser, label printer, PDF archive), three queues, three documents and
/// print tasks in every state — created through the driving ports, so every
/// business rule applies.
module uim.platform.print.application.services.demo_data;

import uim.platform.print;

mixin(ShowModule!());

@safe:

enum string demoPdf = "JVBERi0xLjQKMSAwIG9iajw8L1R5cGUvQ2F0YWxvZy9QYWdlcyAyIDAgUj4+ZW5kb2JqCjIgMCBvYmo8PC9UeXBlL1BhZ2VzL0tpZHNbMyAwIFJdL0NvdW50IDE+PmVuZG9iagozIDAgb2JqPDwvVHlwZS9QYWdlL1BhcmVudCAyIDAgUi9NZWRpYUJveFswIDAgNTk1IDg0Ml0vQ29udGVudHMgNCAwIFIvUmVzb3VyY2VzPDwvRm9udDw8L0YxIDUgMCBSPj4+Pj4+ZW5kb2JqCjQgMCBvYmo8PC9MZW5ndGggNTg+PnN0cmVhbQpCVCAvRjEgMjQgVGYgNzIgNzYwIFRkIChVSU0gUHJpbnQgU2VydmljZSAtIEludm9pY2UgNDcxMSkgVGogRVQKZW5kc3RyZWFtIGVuZG9iago1IDAgb2JqPDwvVHlwZS9Gb250L1N1YnR5cGUvVHlwZTEvQmFzZUZvbnQvSGVsdmV0aWNhPj5lbmRvYmoKdHJhaWxlcjw8L1Jvb3QgMSAwIFI+PgolJUVPRgo=";
enum string demoText = "V2VsY29tZSB0byB0aGUgVUlNIFByaW50IFNlcnZpY2UhCldpbGxrb21tZW4gYmVpbSBVSU0gUHJpbnQgU2VydmljZSEK";
enum string demoZpl = "XlhBXkNJMjheRk81MCw1MF5BME4sNTAsNTBeRkRVSU0gUHJpbnReRlNeRk81MCwxMjBeQlkzXkJDTiwxMDAsWSxOLE5eRkQ0NzExXkZTXlha";

SeedResult seedDemoData(PrtPorts ports, TenantId t, UserId actor) {
  auto system = Caller.system(actor.value);
  if (ports.queues.list(t, system).length > 0)
    throw PrtException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;

  ClientInput client;
  client.name = "Headquarters print client";
  client.description = "Print client in the server room of the headquarters";
  client.clientVersion = "2.4.0";
  client.hostName = "print-agent-hq";
  client.osType = "Linux";
  client.osVersion = "Ubuntu 24.04";
  ports.clients.create(createCommand(t, system, "agent-hq", client));
  r.clients++;

  void printer(string id, string name, string protocol, string host, int port, string queueName, string location,
    string model, string vendor, string[] formats, bool color, bool duplex, string status, string clientId) {
    PrinterInput i;
    i.name = name;
    i.protocol = protocol;
    i.host = host;
    i.port = port;
    i.queueName = queueName;
    i.location = location;
    i.model = model;
    i.vendor = vendor;
    i.supportedFormats = formats;
    i.colorCapable = color;
    i.duplexCapable = duplex;
    i.status = status;
    i.clientId = clientId;
    ports.printers.create(createCommand(t, system, id, i));
    r.printers++;
  }

  printer("office-laser", "Office laser printer", "ipp", "printer-2f.example.com", 631, "ipp/print", "HQ, 2nd floor",
    "LaserJet M479", "HP", ["pdf", "postscript", "pcl", "text"], true, true, "online", "agent-hq");
  printer("label-printer", "Shipping label printer", "raw-socket", "zebra-wh1.example.com", 9100, "", "Warehouse 1",
    "ZT411", "Zebra", ["zpl"], false, false, "online", "agent-hq");
  printer("pdf-archive", "PDF archive", "virtual", "", 0, "", "Document archive", "", "", ["pdf"], true, true,
    "online", "");

  void queue(string id, string name, string printerId, string location, string costCenter, string paper,
    bool isDefault, string status = "active") {
    QueueInput i;
    i.name = name;
    i.description = name ~ " (" ~ location ~ ")";
    i.printerId = printerId;
    i.location = location;
    i.costCenter = costCenter;
    i.paperFormat = paper;
    i.isDefault = isDefault;
    i.status = status;
    ports.queues.create(createCommand(t, system, id, i));
    r.queues++;
  }

  queue("office", "Office documents", "office-laser", "HQ, 2nd floor", "CC-1000", "A4", true);
  queue("labels", "Shipping labels", "label-printer", "Warehouse 1", "CC-4200", "Label-4x6", false);
  queue("archive", "Archive (PDF)", "pdf-archive", "Document archive", "CC-1000", "A4", false, "paused");

  void document(string id, string fileName, string mime, string content, string description) {
    DocumentInput i;
    i.fileName = fileName;
    i.mimeType = mime;
    i.content = content;
    i.description = description;
    ports.documents.create(createCommand(t, system, id, i));
    r.documents++;
  }

  document("invoice-4711", "invoice-4711.pdf", "application/pdf", demoPdf, "Invoice 4711");
  document("welcome", "welcome.txt", "text/plain", demoText, "Welcome page");
  document("label-4711", "label-4711.zpl", "application/vnd.zebra-zpl", demoZpl, "Shipping label of delivery 4711");

  PrintTask task(string queueId, string documentId, string jobName, string sender, int copies, bool color,
    bool duplex, int priority = 5) {
    TaskInput i;
    i.queueId = queueId;
    i.documentId = documentId;
    i.jobName = jobName;
    i.senderApplication = sender;
    i.copies = copies;
    i.colorPrint = color;
    i.duplexPrint = duplex;
    i.priority = priority;
    r.tasks++;
    return ports.tasks.create(createCommand(t, system, "", i));
  }

  void advance(PrintTask x, string[] statuses...) {
    foreach (s; statuses)
      ports.tasks.setStatus(t, x.id, s, s == "failed" ? "Paper jam in tray 2" : "", system);
  }

  advance(task("office", "invoice-4711", "Invoice 4711", "SAP S/4HANA Billing", 2, false, true), "fetched",
    "processing", "printed");
  advance(task("labels", "label-4711", "Delivery 4711", "SAP EWM", 1, false, false, 2), "fetched", "printed");
  advance(task("office", "welcome", "Welcome page", "Onboarding", 1, true, false), "fetched", "failed");
  task("office", "invoice-4711", "Invoice 4711 (copy)", "SAP S/4HANA Billing", 1, false, false);
  task("labels", "label-4711", "Delivery 4711 (reprint)", "SAP EWM", 1, false, false, 1);
  advance(task("archive", "invoice-4711", "Archive invoice 4711", "Archiving", 1, false, false), "cancelled");
  task("archive", "invoice-4711", "Archive invoice 4711 (2nd try)", "Archiving", 1, false, false);
  return r;
}
