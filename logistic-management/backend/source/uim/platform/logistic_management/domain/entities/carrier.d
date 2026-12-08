/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A carrier: a transportation service provider that executes freight
/// orders with the transport modes it offers. Only active carriers take new
/// freight orders; a suspended carrier (e.g. missing insurance) keeps its
/// running orders.
module uim.platform.logistic_management.domain.entities.carrier;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct Carrier {
  mixin TenantEntity!CarrierId;

  string name;
  string description;
  string code; /// unique short code ("DHL", "MAERSK")
  CarrierStatus status = CarrierStatus.active;
  string[] transportModes; /// values of TransportMode
  string contactEmail;
  string contactPhone;
  string street;
  string postalCode;
  string city;
  string country; /// ISO 3166 alpha-2
  string taxId;

  bool isActive() const {
    return status == CarrierStatus.active;
  }

  bool offers(TransportMode mode) const {
    return transportModes.canFind(cast(string) mode);
  }

  void validate() const {
    requireId(id.value, "carrierId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireCode(code);
    if (transportModes.length == 0)
      throw LgmException.ruleViolation("rule.carrierModes");
    foreach (m; transportModes)
      parseDomainEnum!TransportMode(m, "transportModes");
    requireEmail(contactEmail, "contactEmail");
    requireOptionalPhone(contactPhone);
    requireMaxLength(street, 100, "street");
    requireMaxLength(postalCode, 16, "postalCode");
    requireMaxLength(city, 60, "city");
    requireOptionalCountry(country);
    requireMaxLength(taxId, 32, "taxId");
  }
}

///
unittest {
  Carrier c;
  c.id = CarrierId("dhl");
  c.name = "DHL Freight";
  c.code = "DHL";
  assert(failsWith(LgmErrorKind.ruleViolation, () { c.validate(); }));
  c.transportModes = ["road", "rail"];
  c.validate();
  assert(c.isActive && c.offers(TransportMode.rail) && !c.offers(TransportMode.air));
  c.transportModes = ["teleport"];
  assert(failsWith(LgmErrorKind.invalid, () { c.validate(); }));
}
