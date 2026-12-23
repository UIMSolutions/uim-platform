/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A unified customer profile, the result of a composition run: the
/// surviving value of every profile attribute and the records it was
/// merged from. Profiles are replaced by every successful run.
module uim.platform.datasphere_composer.domain.entities.customer_profile;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

struct CustomerProfile {
  mixin TenantEntity!CustomerProfileId;

  string externalId;
  string firstName;
  string lastName;
  string fullName;
  string email;
  string phone;
  string street;
  string city;
  string postalCode;
  string country;
  string countryCode;
  string birthDate;
  string company;
  string[] sourceProductIds; /// data products that contributed
  string[] sourceRecordIds; /// records merged into the profile
  int mergedRecords; /// number of source records
  string runId; /// the run that composed it

  /// Set a profile attribute by name (see profileAttributes).
  void set(string attribute, string value) @trusted {
    switch (attribute) {
      static foreach (a; profileAttributes) {
    case a:
        __traits(getMember, this, a) = value;
        return;
      }
    default:
      return;
    }
  }

  string get(string attribute) const @trusted {
    switch (attribute) {
      static foreach (a; profileAttributes) {
    case a:
        return __traits(getMember, this, a);
      }
    default:
      return "";
    }
  }

  /// The display name: full name, else first and last name, else e-mail or id.
  string name() const {
    if (fullName.length)
      return fullName;
    auto n = [firstName, lastName].filter!(s => s.length).join(" ");
    if (n.length)
      return n;
    return email.length ? email : externalId.length ? externalId : id.value;
  }
}

///
unittest {
  CustomerProfile p;
  p.set("email", "ada@example.com");
  assert(p.email == "ada@example.com" && p.get("email") == "ada@example.com" && p.name == "ada@example.com");
  p.set("firstName", "Ada");
  p.set("lastName", "Lovelace");
  assert(p.name == "Ada Lovelace");
  p.set("salary", "1");
}
