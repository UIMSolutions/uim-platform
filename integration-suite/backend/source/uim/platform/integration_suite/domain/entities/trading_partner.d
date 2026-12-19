/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A trading partner of the B2B integration (Trading Partner Management):
/// who the partner is, which message standard it speaks, how it is
/// identified (e.g. its GLN or DUNS number) and whom to contact.
module uim.platform.integration_suite.domain.entities.trading_partner;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct TradingPartner {
  mixin TenantEntity!TradingPartnerId;

  string name;
  string description;
  PartnerType partnerType = PartnerType.customer;
  B2bStandard standard = B2bStandard.edifact;
  string identifier; /// e.g. GLN "4012345000009" or DUNS
  string identifierScheme = "GLN";
  string country; /// ISO 3166 alpha-2
  string contactName;
  string contactEmail;
  string[] agreements; /// names of the agreements (message types exchanged)
  bool active = true;

  void validate() const {
    requireId(id.value, "partnerId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireMaxLength(identifier, 100, "identifier");
    requireMaxLength(identifierScheme, 30, "identifierScheme");
    if (country.length && (country.length != 2 || !country.all!(c => c >= 'A' && c <= 'Z')))
      throw IsuException.invalid("error.invalidCountry", country);
    requireMaxLength(contactName, 100, "contactName");
    requireEmail(contactEmail, "contactEmail");
    requireLabels(agreements);
  }
}

///
unittest {
  TradingPartner p;
  p.id = TradingPartnerId("acme-retail");
  p.name = "ACME Retail";
  p.country = "DE";
  p.validate();
  p.country = "de";
  assert(failsWith(IsuErrorKind.invalid, () { p.validate(); }));
}
