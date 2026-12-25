/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Rules for user names and passwords.
module uim.platform.agentry.domain.services.credentials;

import std.ascii : isAlphaNum, isDigit, isAlpha;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// User names are case insensitive.
string normalizeUserName(string name) {
  return name.strip.toLower;
}

/// Ids of users, roles and tenants: letters, digits and . _ @ - (1 to 64 characters).
bool isValidKey(string key) {
  return key.length > 0 && key.length <= 64 && key.all!(c => c < 128 && (isAlphaNum(cast(char) c) || "._@-".canFind(c)));
}

enum size_t maxPasswordLength = 256; /// bounds the hashing effort

/// Violated password rules ("" = acceptable).
string passwordProblem(string password, string userName, size_t minLength) {
  import std.utf : count;

  if (password.count < minLength)
    return "the password needs at least %d characters".format(minLength);
  if (password.length > maxPasswordLength)
    return "the password is too long";
  if (!password.any!(c => c < 128 && isAlpha(cast(char) c)) || !password.any!(c => c < 128 && isDigit(cast(char) c)))
    return "the password needs letters and digits";
  if (userName.length >= 3 && password.toLower.canFind(userName.toLower))
    return "the password must not contain the user name";
  return "";
}

///
unittest {
  mixin(ShowTest!("credentials"));

  assert(normalizeUserName(" Ada ") == "ada");
  assert(isValidKey("ada.l@example.com") && !isValidKey("a b") && !isValidKey("") && !isValidKey("ä"));
  assert(passwordProblem("correct-horse-7", "ada", 10) == "");
  assert(passwordProblem("short1", "ada", 10).length);
  assert(passwordProblem("onlyletters", "ada", 10).length);
  assert(passwordProblem("xxAda-1234567", "ada", 10).length);
}
