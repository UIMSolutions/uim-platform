/// The password rules of the site policy for customer passwords:
///
///   basic   at least passwordMinLength characters
///   medium  plus at least one letter and one digit
///   strong  plus upper and lower case letters and a special character
///
/// Always: at most 256 characters, not only digits, and not the local part
/// of the e-mail address ("ada" in ada@example.com).
module uim.platform.customer_identity.domain.services.passwords;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

void requireCustomerPassword(string password, const SitePolicy policy, string email = "") {
  import std.uni : isAlpha, isLower, isUpper, isNumber;

  auto length = password.walkLength;
  if (length < policy.passwordMinLength)
    throw CidException.invalid("error.passwordLength", policy.passwordMinLength.to!string);
  if (password.length > 256)
    throw CidException.invalid("error.passwordLong");
  if (password.all!(c => c >= '0' && c <= '9'))
    throw CidException.invalid("error.passwordDigits");
  auto at = email.indexOf('@');
  if (at >= 3 && password.toLower.canFind(email[0 .. at].toLower))
    throw CidException.invalid("error.passwordEmail");
  bool letter, digit, upper, lower, special;
  foreach (dchar c; password) {
    if (isAlpha(c)) {
      letter = true;
      upper = upper || isUpper(c);
      lower = lower || isLower(c);
    } else if (isNumber(c))
      digit = true;
    else if (c != ' ')
      special = true;
  }
  final switch (policy.passwordStrength) {
  case PasswordStrength.basic:
    return;
  case PasswordStrength.medium:
    if (!letter || !digit)
      throw CidException.invalid("error.passwordMedium");
    return;
  case PasswordStrength.strong:
    if (!upper || !lower || !digit || !special)
      throw CidException.invalid("error.passwordStrong");
    return;
  }
}

///
unittest {
  auto p = defaultSitePolicy();
  p.passwordMinLength = 8;
  p.passwordStrength = PasswordStrength.basic;
  requireCustomerPassword("only letters", p);
  assert(failsWith(CidErrorKind.invalid, () { requireCustomerPassword("12345678", p); }));
  assert(failsWith(CidErrorKind.invalid, () { requireCustomerPassword("short", p); }));
  p.passwordStrength = PasswordStrength.medium;
  assert(failsWith(CidErrorKind.invalid, () { requireCustomerPassword("only letters", p); }));
  requireCustomerPassword("letters and 1 digit", p);
  assert(failsWith(CidErrorKind.invalid, () { requireCustomerPassword("lovelace1815", p, "lovelace@example.com"); }));
  p.passwordStrength = PasswordStrength.strong;
  assert(failsWith(CidErrorKind.invalid, () { requireCustomerPassword("lower and 1 digit", p); }));
  requireCustomerPassword("Ünïcode-Pass9", p);
}
