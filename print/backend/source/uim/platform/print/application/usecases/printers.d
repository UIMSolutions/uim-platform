/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Printers (Manage; the status: Operate). A printer used by a queue cannot
/// be deleted. The port defaults to the port of the protocol.
module uim.platform.print.application.usecases.printers;

import uim.platform.print;

mixin(ShowModule!());

@safe:

class ManagePrintersUseCase : ResourceInteractor!(Printer, PrinterId, PrinterInput), IManagePrinters {
  this(PrtRepositories repos, IClock clock, IAuditTrail audit, IPrtUnitOfWork unitOfWork, PrtPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPrtRepository!(Printer, PrinterId) store() {
    return repos.printers;
  }

  protected override string term() {
    return "printer";
  }

  protected override string eventPrefix() {
    return "printer";
  }

  protected override PrinterInput toInput(const Printer e) {
    return PrinterInput(e.name, e.description, cast(string) e.status, cast(string) e.protocol, e.host, e.port,
      e.queueName, e.location, e.model, e.vendor, e.supportedFormats.dup, e.supportedPaperFormats.dup, e.colorCapable,
      e.duplexCapable, e.clientId.value);
  }

  protected override void fromInput(TenantId t, ref Printer e, PrinterInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.status = parseDomainEnumOr!PrinterStatus(i.status, PrinterStatus.unknown, "status");
    e.protocol = parseDomainEnumOr!PrinterProtocol(i.protocol, PrinterProtocol.ipp, "protocol");
    e.host = i.host.strip;
    e.port = i.port > 0 ? i.port : defaultPort(e.protocol);
    e.queueName = i.queueName.strip;
    e.location = i.location.strip;
    e.model = i.model.strip;
    e.vendor = i.vendor.strip;
    string[] formats;
    foreach (f; i.supportedFormats)
      if (f.strip.length) {
        auto canonical = cast(string) parseDomainEnum!DocumentFormat(f, "supportedFormats");
        if (!formats.canFind(canonical))
          formats ~= canonical;
      }
    e.supportedFormats = formats;
    e.supportedPaperFormats = i.supportedPaperFormats.map!(s => s.strip).filter!(s => s.length > 0).array;
    e.colorCapable = i.colorCapable;
    e.duplexCapable = i.duplexCapable;
    auto client = i.clientId.strip;
    if (client.length)
      required(repos.clients.findById(t, PrintClientId(client)), "client", client);
    e.clientId = PrintClientId(client);
  }

  protected override void authorizeWrite(TenantId t, const Printer e, const Caller caller) {
    caller.require(manageScope);
  }

  protected override void beforeSave(TenantId t, ref Printer e, bool creating, const string[] changed, const Caller caller) {
    if (creating || changed.canFind("status"))
      e.statusChangedAt = now;
  }

  protected override Json beforeRemove(TenantId t, const Printer e, const Caller caller) {
    auto queues = repos.queues.countByReference(t, "printerId", e.id.value);
    if (queues > 0)
      throw PrtException.ruleViolation("rule.printerInUse", e.id.value, queues.to!string);
    return Json.emptyObject;
  }

  Printer setStatus(TenantId t, PrinterId id, string status, const Caller caller) {
    caller.require(operateScope);
    auto e = get(t, id, caller);
    auto to = parseDomainEnum!PrinterStatus(status, "status");
    if (e.status == to)
      return e;
    auto from = e.status;
    e.status = to;
    e.statusChangedAt = now;
    stampUpdated(e, caller.user, now);
    repos.printers.save(e);
    emit("printer.statusChanged", t, caller.user, id.value, Json(["from": Json(cast(string) from), "to": Json(cast(string) to)]));
    return e;
  }
}
