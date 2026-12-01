/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A printer (device) reached by a print client over a protocol. Its
/// capabilities (formats, color, duplex) are checked when tasks are submitted.
module uim.platform.print.domain.entities.printer;

import uim.platform.print;

mixin(ShowModule!());

@safe:

struct Printer {
  mixin TenantEntity!PrinterId;

  string name;
  string description;
  PrinterStatus status = PrinterStatus.unknown;
  PrinterProtocol protocol = PrinterProtocol.ipp;
  string host;
  int port = 631;
  string queueName; /// queue / resource on the device ("ipp/print", "lp")
  string location;
  string model;
  string vendor;
  string[] supportedFormats; /// DocumentFormat values; empty = all
  string[] supportedPaperFormats; /// empty = all
  bool colorCapable;
  bool duplexCapable;
  PrintClientId clientId; /// the print client that drives the printer
  long statusChangedAt;

  /// The device address, e.g. "ipp://printer-01:631/ipp/print" ("" for virtual / usb).
  string uri() const {
    if (host.length == 0)
      return "";
    return cast(string) protocol ~ "://" ~ host ~ ":" ~ port.to!string ~ (queueName.length ? "/" ~ queueName.stripLeft("/") : "");
  }

  bool supportsFormat(DocumentFormat f) const {
    return supportedFormats.length == 0 || supportedFormats.canFind(cast(string) f);
  }

  bool supportsPaper(string paper) const {
    import std.uni : icmp;

    return paper.length == 0 || supportedPaperFormats.length == 0 || supportedPaperFormats.any!(p => icmp(p, paper) == 0);
  }

  void validate() const {
    requireId(id.value, "printerId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    requireMaxLength(description, 2000, "description");
    auto needsHost = protocol != PrinterProtocol.virtual_ && protocol != PrinterProtocol.usb;
    if (needsHost)
      requireText(host, "host");
    requireOptionalHost(host, "host");
    requireRange(port, 1, 65_535, "port");
    requireMaxLength(queueName, 200, "queueName");
    requireMaxLength(location, 200, "location");
    requireMaxLength(model, 100, "model");
    requireMaxLength(vendor, 100, "vendor");
    foreach (f; supportedFormats)
      parseDomainEnum!DocumentFormat(f, "supportedFormats");
    foreach (p; supportedPaperFormats)
      requireMaxLength(p, 32, "supportedPaperFormats");
    requireOptionalId(clientId.value, "clientId");
  }
}

/// Default port of a protocol.
int defaultPort(PrinterProtocol p) pure {
  switch (p) {
  case PrinterProtocol.lpd:
    return 515;
  case PrinterProtocol.rawSocket:
    return 9100;
  case PrinterProtocol.ipps:
    return 443;
  default:
    return 631;
  }
}

///
unittest {
  Printer p;
  p.id = PrinterId("p1");
  p.name = "Floor 2";
  assert(failsWith(PrtErrorKind.invalid, () { p.validate(); }), "ipp needs a host");
  p.host = "printer-01";
  p.queueName = "/ipp/print";
  p.validate();
  assert(p.uri == "ipp://printer-01:631/ipp/print", p.uri);
  assert(p.supportsFormat(DocumentFormat.zpl) && p.supportsPaper("A3"));
  p.supportedFormats = ["pdf"];
  p.supportedPaperFormats = ["A4"];
  assert(!p.supportsFormat(DocumentFormat.zpl) && p.supportsPaper("a4") && !p.supportsPaper("A3"));
  p.supportedFormats = ["docx"];
  assert(failsWith(PrtErrorKind.invalid, () { p.validate(); }));
  p.supportedFormats = null;
  p.protocol = PrinterProtocol.virtual_;
  p.host = "";
  p.validate();
  assert(defaultPort(PrinterProtocol.rawSocket) == 9100);
}
