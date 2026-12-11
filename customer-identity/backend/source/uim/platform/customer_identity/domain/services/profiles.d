/// Profile data of new customers from the claims of an identity provider
/// (social and federated logins): the attribute mapping of the provider
/// ("given_name=firstName", "department=data.department") plus the usual
/// OIDC claims as defaults (email, given_name, family_name, locale, …).
/// Invalid claim values are skipped; the e-mail address is required.
module uim.platform.customer_identity.domain.services.profiles;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// The default mapping of the standard OIDC claims.
enum string[] standardMapping = ["email=email", "given_name=firstName", "family_name=lastName",
    "phone_number=phone", "locale=locale", "birthdate=birthDate", "gender=gender"];

/// Copy the claims onto the customer (only empty attributes are filled).
void applyClaims(ref Customer c, const string[string] claims, const string[] mapping) @trusted {
  auto data = c.profileData.length ? parseJsonString(c.profileData) : Json.emptyObject;
  bool dataChanged;
  foreach (line; standardMapping ~ mapping) {
    auto pair = parseMapping(line);
    auto value = claims.get(pair[0], "").strip;
    if (value.length == 0)
      continue;
    auto target = pair[1];
    if (target.startsWith("data.")) {
      data[target[5 .. $]] = value;
      dataChanged = true;
      continue;
    }
    switch (target) {
    case "email":
      if (c.email.length == 0 && isValidEmail(value))
        c.email = normalizeEmail(value);
      break;
    case "firstName":
      if (c.firstName.length == 0)
        c.firstName = value.length > 100 ? value[0 .. 100] : value;
      break;
    case "lastName":
      if (c.lastName.length == 0)
        c.lastName = value.length > 100 ? value[0 .. 100] : value;
      break;
    case "phone":
      if (c.phone.length == 0 && isValidPhone(value))
        c.phone = value;
      break;
    case "locale":
      if (isValidLocale(value.replace("_", "-")))
        c.locale = value.replace("_", "-");
      break;
    case "country":
      if (c.country.length == 0 && isValidCountry(value.toUpper))
        c.country = value.toUpper;
      break;
    case "birthDate":
      if (c.birthDate.length == 0 && value.length == 10)
        try {
          birthDateTime(value, 0);
          c.birthDate = value;
        } catch (CustomerIdentityException) {
        }
      break;
    case "gender":
      c.gender = domainEnumOr!Gender(value, c.gender);
      break;
    default:
      break;
    }
  }
  if (dataChanged)
    c.profileData = data.toString;
}

///
unittest {
  Customer c;
  applyClaims(c, ["email": "Ada@Example.com", "given_name": "Ada", "family_name": "Lovelace", "locale": "en_GB",
      "department": "R&D", "birthdate": "not a date"], ["department=data.department"]);
  assert(c.email == "ada@example.com" && c.firstName == "Ada" && c.lastName == "Lovelace" && c.locale == "en-GB");
  assert(c.profileData == `{"department":"R&D"}` && c.birthDate == "", c.profileData);
  c.firstName = "Augusta";
  applyClaims(c, ["given_name": "Ada", "gender": "female"], []);
  assert(c.firstName == "Augusta" && c.gender == Gender.female, "only empty attributes are filled");
}
