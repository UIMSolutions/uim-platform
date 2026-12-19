/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.keystore" or "@field.url") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.keystore.domain.exceptions.messages;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    // ── term ────────────────────────────────────────────────────────────────────
    "term.keystore": "Keystore",
    "term.entry": "Key entry",
    "term.keyPassword": "Stored password",
    "term.tenant": "Tenant",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── level ───────────────────────────────────────────────────────────────────
    "level.account": "account",
    "level.application": "application",
    "level.subscription": "subscription",
    // ── field ───────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.accountId": "Account",
    "field.adminPassword": "Administrator password",
    "field.adminUser": "Administrator",
    "field.alias": "Alias",
    "field.applicationId": "Application",
    "field.contactEmail": "Contact e-mail",
    "field.content": "Content",
    "field.date": "Date",
    "field.description": "Description",
    "field.details": "Details",
    "field.displayName": "Display name",
    "field.email": "E-mail",
    "field.entryId": "Key entry",
    "field.entryType": "Entry type",
    "field.eventType": "Event",
    "field.format": "Format",
    "field.issuer": "Issuer",
    "field.keyAlgorithm": "Key algorithm",
    "field.keystoreId": "Keystore",
    "field.language": "Language",
    "field.level": "Level",
    "field.maxEntries": "Max. key entries",
    "field.maxKeystores": "Max. keystores",
    "field.maxPasswords": "Max. stored passwords",
    "field.message": "Message",
    "field.name": "Name",
    "field.password": "Password",
    "field.passwordId": "Stored password",
    "field.plan": "Plan",
    "field.query": "Search term",
    "field.roleId": "Role",
    "field.scopes": "Scopes",
    "field.serialNumber": "Serial number",
    "field.status": "Status",
    "field.subject": "Subject",
    "field.subscriptionId": "Subscription",
    "field.tenant": "Tenant",
    "field.user": "User",
    "field.userId": "User",
    "field.userName": "User name",
    "field.validFrom": "Valid from",
    "field.validTo": "Valid to",
    "field.value": "Value",
    // ── error ───────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' not found",
    "error.exists": "{0} '{1}' already exists",
    "error.required": "{0} is required",
    "error.tooLong": "{0} must not be longer than {1} characters",
    "error.tooLarge": "{0} must not be larger than {1} bytes",
    "error.range": "{0} must be between {1} and {2}",
    "error.invalidId": "{0} '{1}' is invalid (1-64 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidName": "Name '{0}' is invalid (1-200 characters: letters, digits, '.', '_' and '-'; starting with a letter or digit)",
    "error.invalidAlias": "Alias '{0}' is invalid (1-100 characters: letters, digits, '.', '_', '-' and '@'; starting with a letter or digit)",
    "error.invalidValue": "Invalid value for {0}: '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or timestamp",
    "error.invalidContent": "The content cannot be read: {0}",
    "error.invalidKeystore": "The content is no {0} keystore: {1}",
    "error.levelForbids": "{0} is only set for keystores of the level {1}",
    "error.validityOrder": "The end of the validity is before its start",
    "error.tooManyValues": "{0}: at most {1} entries are allowed",
    "error.invalidEmail": "E-mail address '{0}' is invalid",
    "error.immutable": "'{0}' of '{1}' cannot be changed",
    "error.unknownScope": "Unknown scope '{0}' (allowed: {1})",
    "error.missingScope": "Missing authorization (scope) '{0}'",
    "error.roleScopes": "A role needs at least one scope",
    "error.userRoles": "A user needs at least one role",
    "error.passwordLength": "The password must have at least {0} characters",
    "error.passwordDigits": "The password must not consist of digits only",
    "error.passwordLong": "The password is too long",
    "error.requestJson": "The request body is not valid JSON",
    "error.requestObject": "The request body must be a JSON object",
    "error.secret": "A stored secret cannot be opened (was the secret key changed?)",
    // ── rule ────────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} with the name '{1}' already exists",
    "rule.keystoreNameExists": "A keystore '{0}' already exists on the {1} level of '{2}'",
    "rule.aliasExists": "Keystore '{0}' already has an entry with the alias '{1}'",
    "rule.passwordAliasExists": "A password with the alias '{0}' is already stored for '{1}'",
    "rule.noKeystore": "No active keystore '{0}' found ({1})",
    "rule.keystoreDisabled": "Keystore '{0}' is disabled",
    "rule.keystoreAccount": "The keystore '{0}' belongs to account '{1}', not to '{2}'",
    "rule.quotaKeystores": "The plan of tenant '{0}' allows {1} keystores",
    "rule.quotaEntries": "The plan of tenant '{0}' allows {1} key entries",
    "rule.quotaPasswords": "The plan of tenant '{0}' allows {1} stored passwords",
    "rule.providerOnly": "Tenants are managed in the provider tenant '{0}'",
    "rule.providerTenant": "The provider tenant '{0}' cannot be registered, suspended or offboarded",
    "rule.tenantSuspended": "Tenant '{0}' is suspended",
    "rule.tenantHasUsers": "Tenant '{0}' already has users",
    "rule.seedNotEmpty": "Tenant '{0}' already has keystores: demo content needs an empty tenant",
    "rule.lockSelf": "You cannot lock your own account",
    "rule.deleteSelf": "You cannot delete your own account",
    "rule.lastAdmin": "The last administrator cannot be removed, locked or lose the Admin scope",
    "rule.adminRoleScopes": "The scopes of the built-in Administrator role cannot be changed",
    "rule.builtInRole": "The built-in role '{0}' cannot be deleted",
    "rule.roleInUse": "Role '{0}' is still assigned to {1} users",
    "rule.noAdminLeft": "Without the Admin scope of role '{0}' no administrator would remain",
    // ── auth ────────────────────────────────────────────────────────────────────
    "auth.invalidCredentials": "Invalid user name or password",
    "auth.missingCredentials": "User name and password are required",
    "auth.locked": "The account is locked",
    "auth.noScopes": "The account has no roles with scopes",
    "auth.wrongPassword": "The current password is wrong",
    "auth.loginDisabled": "The built-in login is disabled (authMode is not 'jwt')",
    "auth.approuter": "Login is handled by the approuter (XSUAA)",
    "auth.tokenRequired": "A valid bearer token of the built-in login is required",
    "auth.tokensNeedJwt": "Tokens need authMode 'jwt'",
    "auth.userLocked": "The account of '{0}' is locked",
    "auth.tenantSuspended": "Tenant '{0}' is suspended",
    // ── notification ────────────────────────────────────────────────────────────
    "notification.entryExpired": "'{1}' in keystore '{0}' has expired",
    "notification.entryExpiredText": "Expired on {0}. Replace the entry and upload the renewed keystore.",
    "notification.entryExpiring": "'{1}' in keystore '{0}' expires in {2} days",
    "notification.entryExpiringText": "Valid to {0}. Renew it in time and upload the new keystore.",
    "notification.keystoreDisabled": "Keystore '{0}' is disabled",
    "notification.keystoreDisabledText": "Lookups do not find it; applications get the keystore of a less specific level or none.",
    "notification.quota": "Quota of {0} nearly used up",
    "notification.quotaText": "{1} of {2} used in plan {0}.",
    "notification.suspendedTenant": "Tenant '{0}' is suspended",
    "notification.suspendedTenantText": "Its users cannot log in until it is resumed.",
    "notification.change": "{0}: {1}",
    "notification.changeText": "{0} by {1}",
    "notification.lockedUser": "User '{0}' is locked",
    "notification.lockedUserText": "The account is locked; unlock it in the administration.",
    "notification.failedLogins": "{0} failed logins in the last 24 hours",
    "notification.failedLoginsText": "Check the audit log for attacks or forgotten passwords.",
    // ── change ──────────────────────────────────────────────────────────────────
    "change.keystore.created": "Keystore uploaded",
    "change.keystore.updated": "Keystore changed",
    "change.keystore.deleted": "Keystore deleted",
    "change.entry.created": "Key entry imported",
    "change.entry.updated": "Key entry changed",
    "change.entry.deleted": "Key entry deleted",
    "change.keyPassword.created": "Password stored",
    "change.keyPassword.updated": "Stored password changed",
    "change.keyPassword.deleted": "Stored password deleted",
    // ── misc ────────────────────────────────────────────────────────────────────
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.keystores": "keystores",
    "quota.entries": "key entries",
    "quota.passwords": "stored passwords",
  ];

  german = [
    // ── term ────────────────────────────────────────────────────────────────────
    "term.keystore": "Keystore",
    "term.entry": "Schlüsseleintrag",
    "term.keyPassword": "Gespeichertes Kennwort",
    "term.tenant": "Mandant",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    // ── level ───────────────────────────────────────────────────────────────────
    "level.account": "Konto",
    "level.application": "Anwendung",
    "level.subscription": "Subskription",
    // ── field ───────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.accountId": "Konto",
    "field.adminPassword": "Administrator-Kennwort",
    "field.adminUser": "Administrator",
    "field.alias": "Alias",
    "field.applicationId": "Anwendung",
    "field.contactEmail": "Kontakt-E-Mail",
    "field.content": "Inhalt",
    "field.date": "Datum",
    "field.description": "Beschreibung",
    "field.details": "Details",
    "field.displayName": "Anzeigename",
    "field.email": "E-Mail",
    "field.entryId": "Schlüsseleintrag",
    "field.entryType": "Eintragstyp",
    "field.eventType": "Ereignis",
    "field.format": "Format",
    "field.issuer": "Aussteller",
    "field.keyAlgorithm": "Schlüsselalgorithmus",
    "field.keystoreId": "Keystore",
    "field.language": "Sprache",
    "field.level": "Ebene",
    "field.maxEntries": "Max. Schlüsseleinträge",
    "field.maxKeystores": "Max. Keystores",
    "field.maxPasswords": "Max. gespeicherte Kennwörter",
    "field.message": "Nachricht",
    "field.name": "Name",
    "field.password": "Kennwort",
    "field.passwordId": "Gespeichertes Kennwort",
    "field.plan": "Plan",
    "field.query": "Suchbegriff",
    "field.roleId": "Rolle",
    "field.scopes": "Scopes",
    "field.serialNumber": "Seriennummer",
    "field.status": "Status",
    "field.subject": "Inhaber",
    "field.subscriptionId": "Subskription",
    "field.tenant": "Mandant",
    "field.user": "Benutzer",
    "field.userId": "Benutzer",
    "field.userName": "Benutzername",
    "field.validFrom": "Gültig ab",
    "field.validTo": "Gültig bis",
    "field.value": "Wert",
    // ── error ───────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' wurde nicht gefunden",
    "error.exists": "{0} '{1}' existiert bereits",
    "error.required": "{0} ist erforderlich",
    "error.tooLong": "{0} darf höchstens {1} Zeichen lang sein",
    "error.tooLarge": "{0} darf höchstens {1} Bytes groß sein",
    "error.range": "{0} muss zwischen {1} und {2} liegen",
    "error.invalidId": "{0} '{1}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidName": "Name '{0}' ist ungültig (1-200 Zeichen: Buchstaben, Ziffern, '.', '_' und '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidAlias": "Alias '{0}' ist ungültig (1-100 Zeichen: Buchstaben, Ziffern, '.', '_', '-' und '@'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
    "error.invalidContent": "Der Inhalt kann nicht gelesen werden: {0}",
    "error.invalidKeystore": "Der Inhalt ist kein {0}-Keystore: {1}",
    "error.levelForbids": "{0} wird nur bei Keystores der Ebene {1} angegeben",
    "error.validityOrder": "Das Ende der Gültigkeit liegt vor ihrem Beginn",
    "error.tooManyValues": "{0}: höchstens {1} Einträge sind erlaubt",
    "error.invalidEmail": "E-Mail-Adresse '{0}' ist ungültig",
    "error.immutable": "'{0}' von '{1}' kann nicht geändert werden",
    "error.unknownScope": "Unbekannter Scope '{0}' (erlaubt: {1})",
    "error.missingScope": "Fehlende Berechtigung (Scope) '{0}'",
    "error.roleScopes": "Eine Rolle benötigt mindestens einen Scope",
    "error.userRoles": "Ein Benutzer benötigt mindestens eine Rolle",
    "error.passwordLength": "Das Kennwort muss mindestens {0} Zeichen lang sein",
    "error.passwordDigits": "Das Kennwort darf nicht nur aus Ziffern bestehen",
    "error.passwordLong": "Das Kennwort ist zu lang",
    "error.requestJson": "Der Request-Body ist kein gültiges JSON",
    "error.requestObject": "Der Request-Body muss ein JSON-Objekt sein",
    "error.secret": "Ein gespeichertes Geheimnis kann nicht geöffnet werden (wurde der Schlüssel geändert?)",
    // ── rule ────────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} mit dem Namen '{1}' existiert bereits",
    "rule.keystoreNameExists": "Ein Keystore '{0}' existiert auf der Ebene {1} von '{2}' bereits",
    "rule.aliasExists": "Keystore '{0}' hat bereits einen Eintrag mit dem Alias '{1}'",
    "rule.passwordAliasExists": "Für '{1}' ist bereits ein Kennwort mit dem Alias '{0}' gespeichert",
    "rule.noKeystore": "Kein aktiver Keystore '{0}' gefunden ({1})",
    "rule.keystoreDisabled": "Keystore '{0}' ist deaktiviert",
    "rule.keystoreAccount": "Der Keystore '{0}' gehört zum Konto '{1}', nicht zu '{2}'",
    "rule.quotaKeystores": "Der Plan des Mandanten '{0}' erlaubt {1} Keystores",
    "rule.quotaEntries": "Der Plan des Mandanten '{0}' erlaubt {1} Schlüsseleinträge",
    "rule.quotaPasswords": "Der Plan des Mandanten '{0}' erlaubt {1} gespeicherte Kennwörter",
    "rule.providerOnly": "Mandanten werden im Provider-Mandanten '{0}' verwaltet",
    "rule.providerTenant": "Der Provider-Mandant '{0}' kann nicht registriert, gesperrt oder entfernt werden",
    "rule.tenantSuspended": "Mandant '{0}' ist gesperrt",
    "rule.tenantHasUsers": "Mandant '{0}' hat bereits Benutzer",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Keystores: Demo-Inhalte benötigen einen leeren Mandanten",
    "rule.lockSelf": "Sie können Ihr eigenes Konto nicht sperren",
    "rule.deleteSelf": "Sie können Ihr eigenes Konto nicht löschen",
    "rule.lastAdmin": "Der letzte Administrator kann nicht entfernt, gesperrt oder um den Admin-Scope gebracht werden",
    "rule.adminRoleScopes": "Die Scopes der eingebauten Rolle Administrator können nicht geändert werden",
    "rule.builtInRole": "Die eingebaute Rolle '{0}' kann nicht gelöscht werden",
    "rule.roleInUse": "Rolle '{0}' ist noch {1} Benutzern zugeordnet",
    "rule.noAdminLeft": "Ohne den Admin-Scope der Rolle '{0}' bliebe kein Administrator übrig",
    // ── auth ────────────────────────────────────────────────────────────────────
    "auth.invalidCredentials": "Benutzername oder Kennwort ist falsch",
    "auth.missingCredentials": "Benutzername und Kennwort sind erforderlich",
    "auth.locked": "Das Konto ist gesperrt",
    "auth.noScopes": "Das Konto hat keine Rollen mit Scopes",
    "auth.wrongPassword": "Das aktuelle Kennwort ist falsch",
    "auth.loginDisabled": "Die eingebaute Anmeldung ist ausgeschaltet (authMode ist nicht 'jwt')",
    "auth.approuter": "Die Anmeldung erfolgt über den Approuter (XSUAA)",
    "auth.tokenRequired": "Ein gültiges Bearer-Token der eingebauten Anmeldung ist erforderlich",
    "auth.tokensNeedJwt": "Tokens erfordern authMode 'jwt'",
    "auth.userLocked": "Das Konto von '{0}' ist gesperrt",
    "auth.tenantSuspended": "Mandant '{0}' ist gesperrt",
    // ── notification ────────────────────────────────────────────────────────────
    "notification.entryExpired": "'{1}' in Keystore '{0}' ist abgelaufen",
    "notification.entryExpiredText": "Abgelaufen am {0}. Ersetzen Sie den Eintrag und laden Sie den erneuerten Keystore hoch.",
    "notification.entryExpiring": "'{1}' in Keystore '{0}' läuft in {2} Tagen ab",
    "notification.entryExpiringText": "Gültig bis {0}. Erneuern Sie ihn rechtzeitig und laden Sie den neuen Keystore hoch.",
    "notification.keystoreDisabled": "Keystore '{0}' ist deaktiviert",
    "notification.keystoreDisabledText": "Lookups finden ihn nicht; Anwendungen erhalten den Keystore einer weniger spezifischen Ebene oder keinen.",
    "notification.quota": "Kontingent für {0} fast ausgeschöpft",
    "notification.quotaText": "{1} von {2} im Plan {0} verwendet.",
    "notification.suspendedTenant": "Mandant '{0}' ist gesperrt",
    "notification.suspendedTenantText": "Seine Benutzer können sich erst nach der Freigabe wieder anmelden.",
    "notification.change": "{0}: {1}",
    "notification.changeText": "{0} von {1}",
    "notification.lockedUser": "Benutzer '{0}' ist gesperrt",
    "notification.lockedUserText": "Das Konto ist gesperrt; entsperren Sie es in der Administration.",
    "notification.failedLogins": "{0} fehlgeschlagene Anmeldungen in den letzten 24 Stunden",
    "notification.failedLoginsText": "Prüfen Sie das Audit-Protokoll auf Angriffe oder vergessene Kennwörter.",
    // ── change ──────────────────────────────────────────────────────────────────
    "change.keystore.created": "Keystore hochgeladen",
    "change.keystore.updated": "Keystore geändert",
    "change.keystore.deleted": "Keystore gelöscht",
    "change.entry.created": "Schlüsseleintrag importiert",
    "change.entry.updated": "Schlüsseleintrag geändert",
    "change.entry.deleted": "Schlüsseleintrag gelöscht",
    "change.keyPassword.created": "Kennwort gespeichert",
    "change.keyPassword.updated": "Gespeichertes Kennwort geändert",
    "change.keyPassword.deleted": "Gespeichertes Kennwort gelöscht",
    // ── misc ────────────────────────────────────────────────────────────────────
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.keystores": "Keystores",
    "quota.entries": "Schlüsseleinträge",
    "quota.passwords": "gespeicherte Kennwörter",
  ];
}

/// "de-DE,de;q=0.9,en;q=0.8" → "de"; unsupported or empty → fallback.
string normalizeLanguage(string header, string fallback = "en") pure {
  foreach (part; header.split(",")) {
    auto tag = part.strip;
    auto semicolon = tag.indexOf(';');
    if (semicolon >= 0)
      tag = tag[0 .. semicolon].strip;
    foreach (sep; ['-', '_'])
      if (tag.indexOf(sep) > 0)
        tag = tag[0 .. tag.indexOf(sep)];
    tag = tag.toLower;
    if (tag == "en" || tag == "de")
      return tag;
  }
  return fallback;
}

/// The text of a catalog key in a language (English, then the key as fallback).
string catalogText(string language, string key) @trusted {
  if (language == "de")
    if (auto t = key in german)
      return *t;
  if (auto t = key in english)
    return *t;
  return key;
}

/// Render a message: the template of the key with the (translated) arguments.
string renderMessage(string language, string key, const string[] args) {
  auto text = catalogText(language, key);
  foreach (i, a; args) {
    auto value = a.length > 1 && a[0] == '@' ? catalogText(language, a[1 .. $]) : a;
    text = text.replace("{" ~ i.to!string ~ "}", value);
  }
  return text;
}

/// A stored message (key and arguments in one text, e.g. the result of a
/// lookup), rendered later in the reader's language.
string encodeMessage(string key, const string[] args...) {
  string text = key;
  foreach (a; args)
    text ~= "\x1f" ~ a.replace("\x1f", " ");
  return text;
}

/// Render a stored message; plain texts (without a known key) stay as they are.
string decodeMessage(string language, string stored) {
  if (stored.length == 0)
    return "";
  auto parts = stored.split("\x1f");
  if (catalogText("en", parts[0]) == parts[0])
    return stored.replace("\x1f", " ");
  return renderMessage(language, parts[0], parts[1 .. $]);
}

/// All message keys (tests: both languages are complete).
string[] catalogKeys(string language) @trusted {
  return (language == "de" ? german.keys : english.keys).dup.sort.array;
}

///
unittest {
  assert(normalizeLanguage("de-DE,de;q=0.9,en;q=0.8") == "de" && normalizeLanguage("fr-FR, en;q=0.5") == "en");
  assert(normalizeLanguage("", "de") == "de" && normalizeLanguage("de_AT") == "de" && normalizeLanguage("pt") == "en");
  assert(renderMessage("en", "error.required", ["@field.name"]) == "Name is required");
  assert(renderMessage("de", "error.required", ["@field.name"]) == "Name ist erforderlich");
  assert(renderMessage("fr", "error.notFound", ["@term.keystore", "erp"]) == "Keystore 'erp' not found");
  assert(renderMessage("de", "error.notFound", ["@term.entry", "e1"]) == "Schlüsseleintrag 'e1' wurde nicht gefunden");
  assert(renderMessage("de", "error.levelForbids", ["@field.subscriptionId", "@level.subscription"]) == "Subskription wird nur bei Keystores der Ebene Subskription angegeben");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  auto stored = encodeMessage("rule.noKeystore", "client.p12", "acme");
  assert(decodeMessage("en", stored) == "No active keystore 'client.p12' found (acme)" && decodeMessage("de", stored) == "Kein aktiver Keystore 'client.p12' gefunden (acme)");
  assert(decodeMessage("de", "plain text") == "plain text" && decodeMessage("en", "") == "");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
