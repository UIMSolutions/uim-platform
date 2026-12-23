/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The names behind the references of a resource ("patientId" → "Lovelace,
/// Ada"), read once per request.
module uim.platform.health_fhir.application.services.labels;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

class ReferenceLabels {
  private HealthFhirPorts ports;
  private TenantId tenant;
  private bool many;
  private string[string] known; /// "Patient/p1" → label
  private bool[string] loaded;
  private Caller system;

  /// many: load all labels of a type at once (lists) instead of one by one.
  this(HealthFhirPorts ports, TenantId tenant, bool many) {
    this.ports = ports;
    this.tenant = tenant;
    this.many = many;
    system = Caller.system();
  }

  /// The label of a reference ("" if not set, the id if it cannot be resolved).
  string opIndex(TId)(TId id) if (isResourceId!TId) {
    alias R = EntityOfId!TId;
    if (id.isNull)
      return "";
    auto port = __traits(getMember, ports, memberOf!R);
    if (many && R.stringof !in loaded) {
      loaded[R.stringof] = true;
      foreach (e; port.list(tenant, system))
        known[R.stringof ~ "/" ~ e.id.value] = e.label;
    }
    auto key = R.stringof ~ "/" ~ id.value;
    if (auto label = key in known)
      return *label;
    string label = id.value;
    if (!many)
      try
        label = port.get(tenant, id, system).label;
      catch (HealthFhirException) {
      }
    known[key] = label;
    return label;
  }
}

/// When an observation was made: its effective time, else its creation.
long observedAt(const Observation o) {
  auto at = fhirTimeStart(o.effectiveAt);
  return at ? at : o.createdAt.toStdTime;
}
