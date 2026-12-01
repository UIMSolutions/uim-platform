/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.application" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.ui_flexibility.domain.exceptions.messages;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    // ── terms (resources) ──────────────────────────────────────────────────
    "term.application": "Application",
    "term.change": "Change",
    "term.variant": "Variant",
    "term.version": "Version",
    "term.draft": "Draft of application",
    "term.personalization": "Personalization",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── fields ─────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.applicationId": "Application",
    "field.appVersion": "App version",
    "field.aspect": "Aspect",
    "field.changeType": "Change type",
    "field.content": "Content",
    "field.controlId": "Control",
    "field.controlType": "Control type",
    "field.date": "Date",
    "field.dependentSelectors": "Dependent control",
    "field.description": "Description",
    "field.details": "Details",
    "field.displayName": "Display name",
    "field.eventType": "Event type",
    "field.language": "Language",
    "field.layer": "Layer",
    "field.message": "Message",
    "field.name": "Name",
    "field.owner": "Owner",
    "field.password": "Password",
    "field.persistencyKey": "Variant management",
    "field.roleId": "Role",
    "field.scope": "Scope",
    "field.selector": "Control",
    "field.status": "Status",
    "field.subject": "Subject",
    "field.tenant": "Tenant",
    "field.title": "Title",
    "field.userId": "User",
    "field.userName": "User name",
    "field.validFrom": "Valid from",
    "field.validTo": "Valid to",
    "field.value": "Value",
    "field.variantType": "Variant type",
    "field.versionId": "Version",
    "field.versionNumber": "Version number",
    "field.visibility": "Visibility",
    // ── input errors ───────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' not found",
    "error.exists": "{0} '{1}' already exists",
    "error.required": "{0} is required",
    "error.tooLong": "{0} must not exceed {1} characters",
    "error.range": "{0} must be between {1} and {2}",
    "error.invalidId": "{0} '{1}' is invalid (1-64 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidSelector": "{0} '{1}' is not a valid control ID (letters, digits, '.', '_', '-', ':')",
    "error.invalidNamespace": "Namespace '{0}' is invalid (dot separated names, e.g. my.company.app)",
    "error.invalidValue": "Invalid {0} '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or date-time",
    "error.invalidJson": "{0} is not valid JSON",
    "error.jsonObject": "{0} must be a JSON object",
    "error.contentTooLarge": "{0} exceeds {1} bytes",
    "error.invalidEmail": "E-mail '{0}' is not valid",
    "error.immutable": "'{0}' of '{1}' cannot be changed",
    "error.validity": "Valid to must be after valid from",
    "error.draftNumber": "A draft has no version number",
    "error.versionNumber": "An activated version needs a version number",
    "error.unknownScope": "Unknown scope '{0}' (allowed: {1})",
    "error.missingScope": "Missing scope '{0}'",
    "error.otherUser": "Only administrators may act on the personalization of other users",
    "error.userIdLayer": "A user can only be given for USER layer content",
    "error.roleScopes": "A role needs at least one scope",
    "error.userRoles": "A user needs at least one role",
    "error.passwordLength": "The password must have at least {0} characters",
    "error.passwordDigits": "The password must not consist of digits only",
    "error.passwordLong": "The password is too long",
    "error.requestJson": "The request body is not valid JSON",
    "error.requestObject": "The request body must be a JSON object",
    // ── business rules ─────────────────────────────────────────────────────
    "rule.applicationInactive": "Application '{0}' is inactive",
    "rule.adaptationDisabled": "Key user adaptation is switched off for application '{0}'",
    "rule.personalizationDisabled": "Personalization is switched off for application '{0}'",
    "rule.tooManyChanges": "Application '{0}' has reached the limit of {1} changes",
    "rule.versionNotDraft": "Version '{0}' is not a draft: its content cannot be changed",
    "rule.draftExists": "Application '{0}' already has a draft",
    "rule.draftPending": "Application '{0}' has an open draft: activate or discard it first",
    "rule.alreadyActive": "Version '{0}' is already active",
    "rule.deleteActive": "The active version '{0}' cannot be deleted",
    "rule.variantName": "A variant '{0}' already exists for '{1}'",
    "rule.personalizationExists": "A personalization of '{0}' ({1}) already exists: '{2}'",
    "rule.seedNotEmpty": "Tenant '{0}' already has applications: demo content needs an empty tenant",
    "rule.lockSelf": "You cannot lock your own account",
    "rule.deleteSelf": "You cannot delete your own account",
    "rule.lastAdmin": "The last administrator cannot be removed, locked or lose the Admin scope",
    "rule.adminRoleScopes": "The scopes of the built-in Administrator role cannot be changed",
    "rule.builtInRole": "The built-in role '{0}' cannot be deleted",
    "rule.roleInUse": "Role '{0}' is still assigned to {1} users",
    "rule.noAdminLeft": "Without the Admin scope of role '{0}' no administrator would remain",
    // ── authentication ─────────────────────────────────────────────────────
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
  ];
  german = [
    "term.application": "Anwendung",
    "term.change": "Änderung",
    "term.variant": "Variante",
    "term.version": "Version",
    "term.draft": "Entwurf der Anwendung",
    "term.personalization": "Personalisierung",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    "field.id": "ID",
    "field.applicationId": "Anwendung",
    "field.appVersion": "App-Version",
    "field.aspect": "Aspekt",
    "field.changeType": "Änderungsart",
    "field.content": "Inhalt",
    "field.controlId": "Steuerelement",
    "field.controlType": "Steuerelementtyp",
    "field.date": "Datum",
    "field.dependentSelectors": "Abhängiges Steuerelement",
    "field.description": "Beschreibung",
    "field.details": "Details",
    "field.displayName": "Anzeigename",
    "field.eventType": "Ereignisart",
    "field.language": "Sprache",
    "field.layer": "Ebene",
    "field.message": "Meldung",
    "field.name": "Name",
    "field.owner": "Verantwortlich",
    "field.password": "Kennwort",
    "field.persistencyKey": "Variantenverwaltung",
    "field.roleId": "Rolle",
    "field.scope": "Geltungsbereich",
    "field.selector": "Steuerelement",
    "field.status": "Status",
    "field.subject": "Objekt",
    "field.tenant": "Mandant",
    "field.title": "Titel",
    "field.userId": "Benutzer",
    "field.userName": "Benutzername",
    "field.validFrom": "Gültig ab",
    "field.validTo": "Gültig bis",
    "field.value": "Wert",
    "field.variantType": "Variantentyp",
    "field.versionId": "Version",
    "field.versionNumber": "Versionsnummer",
    "field.visibility": "Sichtbarkeit",
    "error.notFound": "{0} '{1}' wurde nicht gefunden",
    "error.exists": "{0} '{1}' existiert bereits",
    "error.required": "{0} ist erforderlich",
    "error.tooLong": "{0} darf höchstens {1} Zeichen lang sein",
    "error.range": "{0} muss zwischen {1} und {2} liegen",
    "error.invalidId": "{0} '{1}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidSelector": "{0} '{1}' ist keine gültige Steuerelement-ID (Buchstaben, Ziffern, '.', '_', '-', ':')",
    "error.invalidNamespace": "Namensraum '{0}' ist ungültig (durch Punkte getrennte Namen, z. B. my.company.app)",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
    "error.invalidJson": "{0} ist kein gültiges JSON",
    "error.jsonObject": "{0} muss ein JSON-Objekt sein",
    "error.contentTooLarge": "{0} überschreitet {1} Bytes",
    "error.invalidEmail": "E-Mail-Adresse '{0}' ist ungültig",
    "error.immutable": "'{0}' von '{1}' kann nicht geändert werden",
    "error.validity": "Gültig bis muss nach Gültig ab liegen",
    "error.draftNumber": "Ein Entwurf hat keine Versionsnummer",
    "error.versionNumber": "Eine aktivierte Version benötigt eine Versionsnummer",
    "error.unknownScope": "Unbekannter Scope '{0}' (erlaubt: {1})",
    "error.missingScope": "Fehlende Berechtigung (Scope) '{0}'",
    "error.otherUser": "Nur Administratoren dürfen die Personalisierung anderer Benutzer bearbeiten",
    "error.userIdLayer": "Ein Benutzer kann nur für Inhalte der Ebene USER angegeben werden",
    "error.roleScopes": "Eine Rolle benötigt mindestens einen Scope",
    "error.userRoles": "Ein Benutzer benötigt mindestens eine Rolle",
    "error.passwordLength": "Das Kennwort muss mindestens {0} Zeichen lang sein",
    "error.passwordDigits": "Das Kennwort darf nicht nur aus Ziffern bestehen",
    "error.passwordLong": "Das Kennwort ist zu lang",
    "error.requestJson": "Der Request-Body ist kein gültiges JSON",
    "error.requestObject": "Der Request-Body muss ein JSON-Objekt sein",
    "rule.applicationInactive": "Anwendung '{0}' ist inaktiv",
    "rule.adaptationDisabled": "Die Key-User-Anpassung ist für Anwendung '{0}' ausgeschaltet",
    "rule.personalizationDisabled": "Die Personalisierung ist für Anwendung '{0}' ausgeschaltet",
    "rule.tooManyChanges": "Anwendung '{0}' hat die Grenze von {1} Änderungen erreicht",
    "rule.versionNotDraft": "Version '{0}' ist kein Entwurf: ihr Inhalt kann nicht geändert werden",
    "rule.draftExists": "Anwendung '{0}' hat bereits einen Entwurf",
    "rule.draftPending": "Anwendung '{0}' hat einen offenen Entwurf: zuerst aktivieren oder verwerfen",
    "rule.alreadyActive": "Version '{0}' ist bereits aktiv",
    "rule.deleteActive": "Die aktive Version '{0}' kann nicht gelöscht werden",
    "rule.variantName": "Eine Variante '{0}' existiert bereits für '{1}'",
    "rule.personalizationExists": "Eine Personalisierung von '{0}' ({1}) existiert bereits: '{2}'",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Anwendungen: Demo-Inhalte benötigen einen leeren Mandanten",
    "rule.lockSelf": "Sie können Ihr eigenes Konto nicht sperren",
    "rule.deleteSelf": "Sie können Ihr eigenes Konto nicht löschen",
    "rule.lastAdmin": "Der letzte Administrator kann nicht entfernt, gesperrt oder um den Admin-Scope gebracht werden",
    "rule.adminRoleScopes": "Die Scopes der eingebauten Rolle Administrator können nicht geändert werden",
    "rule.builtInRole": "Die eingebaute Rolle '{0}' kann nicht gelöscht werden",
    "rule.roleInUse": "Rolle '{0}' ist noch {1} Benutzern zugeordnet",
    "rule.noAdminLeft": "Ohne den Admin-Scope der Rolle '{0}' bliebe kein Administrator übrig",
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
  assert(renderMessage("fr", "error.notFound", ["@term.change", "c1"]) == "Change 'c1' not found");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
