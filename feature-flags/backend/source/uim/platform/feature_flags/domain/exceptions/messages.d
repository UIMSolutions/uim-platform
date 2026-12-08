/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.flag" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.feature_flags.domain.exceptions.messages;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    // ── term ───────────────────────────────────────────────────────────────────
    "term.instance": "Service instance",
    "term.flag": "Flag",
    "term.rule": "Rule",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── field ──────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.attribute": "Attribute",
    "field.date": "Date",
    "field.defaultVariation": "Default variation",
    "field.description": "Description",
    "field.details": "Details",
    "field.displayName": "Display name",
    "field.email": "E-mail",
    "field.environment": "Environment",
    "field.eventType": "Event",
    "field.expiresAt": "Expires on",
    "field.flagId": "Flag",
    "field.identifier": "Identifier",
    "field.identifiers": "Identifiers",
    "field.instanceId": "Service instance",
    "field.labels": "Labels",
    "field.language": "Language",
    "field.message": "Message",
    "field.name": "Name",
    "field.offVariation": "Off variation",
    "field.operator": "Operator",
    "field.owner": "Owner",
    "field.password": "Password",
    "field.percentage": "Percentage",
    "field.priority": "Priority",
    "field.query": "Search term",
    "field.roleId": "Role",
    "field.ruleId": "Rule",
    "field.ruleType": "Rule type",
    "field.scopes": "Scopes",
    "field.state": "State",
    "field.subject": "Subject",
    "field.tenant": "Tenant",
    "field.type": "Type",
    "field.userId": "User",
    "field.userName": "User name",
    "field.value": "Value",
    "field.values": "Values",
    "field.variation": "Variation",
    "field.variations": "Variations",
    // ── error ──────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' not found",
    "error.exists": "{0} '{1}' already exists",
    "error.required": "{0} is required",
    "error.tooLong": "{0} must not be longer than {1} characters",
    "error.range": "{0} must be between {1} and {2}",
    "error.invalidId": "{0} '{1}' is invalid (1-64 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidValue": "Invalid value for {0}: '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or timestamp",
    "error.invalidFlagName": "Flag name '{0}' is invalid (1-128 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidAttribute": "Attribute name '{0}' is invalid (1-64 characters: letters, digits, '.', '_', '-')",
    "error.invalidPair": "'{0}' is no attribute (name=value)",
    "error.tooManyLabels": "At most {0} labels are allowed",
    "error.tooManyValues": "{0}: at most {1} entries are allowed",
    "error.singleValue": "The operator '{0}' compares with exactly one value",
    "error.booleanVariations": "A boolean flag has exactly the variations 'true' and 'false'",
    "error.variationCount": "A flag has 2 to {0} variations",
    "error.variationType": "Variation '{0}' is no {1} value",
    "error.duplicateVariation": "Variation '{0}' is listed twice",
    "error.unknownVariation": "{0} '{1}' is not one of the variations of the flag",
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
    "error.tooManyFlags": "At most {0} flags can be evaluated at once",
    // ── rule ───────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} with the name '{1}' already exists",
    "rule.flagNameExists": "Service instance '{0}' already has a flag '{1}'",
    "rule.flagArchived": "Flag '{0}' is archived: restore it before changing it",
    "rule.flagNotArchived": "Flag '{0}' is not archived",
    "rule.variationInUse": "Variation '{0}' is served by rule '{1}'",
    "rule.copySameInstance": "A flag is copied into another service instance",
    "rule.seedNotEmpty": "Tenant '{0}' already has service instances: demo content needs an empty tenant",
    "rule.lockSelf": "You cannot lock your own account",
    "rule.deleteSelf": "You cannot delete your own account",
    "rule.lastAdmin": "The last administrator cannot be removed, locked or lose the Admin scope",
    "rule.adminRoleScopes": "The scopes of the built-in Administrator role cannot be changed",
    "rule.builtInRole": "The built-in role '{0}' cannot be deleted",
    "rule.roleInUse": "Role '{0}' is still assigned to {1} users",
    "rule.noAdminLeft": "Without the Admin scope of role '{0}' no administrator would remain",
    // ── auth ───────────────────────────────────────────────────────────────────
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
    // ── notification ───────────────────────────────────────────────────────────
    "notification.flagExpired": "Flag '{0}' has expired",
    "notification.flagExpiredText": "The temporary flag of '{1}' expired on {2}. Remove it from the code and archive it.",
    "notification.flagExpiring": "Flag '{0}' expires soon",
    "notification.flagExpiringText": "The temporary flag of '{1}' expires on {2}.",
    "notification.flagUnused": "Flag '{0}' is not evaluated",
    "notification.flagUnusedText": "The enabled flag of '{1}' has not been evaluated for {2} days. Is it still in use?",
    "notification.change": "{0}: {1}",
    "notification.changeText": "{0} by {1}",
    "notification.lockedUser": "User '{0}' is locked",
    "notification.lockedUserText": "The account is locked; unlock it in the administration.",
    "notification.failedLogins": "{0} failed logins in the last 24 hours",
    "notification.failedLoginsText": "Check the audit log for attacks or forgotten passwords.",
    "change.flag.created": "Flag created",
    "change.flag.updated": "Flag changed",
    "change.flag.deleted": "Flag deleted",
    "change.flag.enabled": "Flag enabled",
    "change.flag.disabled": "Flag disabled",
    "change.flag.archived": "Flag archived",
    "change.flag.restored": "Flag restored",
    "change.flag.copied": "Flag copied",
    "change.rule.created": "Rule created",
    "change.rule.updated": "Rule changed",
    "change.rule.deleted": "Rule deleted",
    "change.instance.created": "Service instance created",
    "change.instance.updated": "Service instance changed",
    "change.instance.deleted": "Service instance deleted",
  ];

  german = [
    // ── term ───────────────────────────────────────────────────────────────────
    "term.instance": "Serviceinstanz",
    "term.flag": "Flag",
    "term.rule": "Regel",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    // ── field ──────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.attribute": "Attribut",
    "field.date": "Datum",
    "field.defaultVariation": "Standardvariante",
    "field.description": "Beschreibung",
    "field.details": "Details",
    "field.displayName": "Anzeigename",
    "field.email": "E-Mail",
    "field.environment": "Umgebung",
    "field.eventType": "Ereignis",
    "field.expiresAt": "Läuft ab am",
    "field.flagId": "Flag",
    "field.identifier": "Kennung",
    "field.identifiers": "Kennungen",
    "field.instanceId": "Serviceinstanz",
    "field.labels": "Labels",
    "field.language": "Sprache",
    "field.message": "Meldung",
    "field.name": "Name",
    "field.offVariation": "Aus-Variante",
    "field.operator": "Operator",
    "field.owner": "Verantwortlich",
    "field.password": "Kennwort",
    "field.percentage": "Prozentsatz",
    "field.priority": "Priorität",
    "field.query": "Suchbegriff",
    "field.roleId": "Rolle",
    "field.ruleId": "Regel",
    "field.ruleType": "Regeltyp",
    "field.scopes": "Scopes",
    "field.state": "Zustand",
    "field.subject": "Betreff",
    "field.tenant": "Mandant",
    "field.type": "Typ",
    "field.userId": "Benutzer",
    "field.userName": "Benutzername",
    "field.value": "Wert",
    "field.values": "Werte",
    "field.variation": "Variante",
    "field.variations": "Varianten",
    // ── error ──────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' wurde nicht gefunden",
    "error.exists": "{0} '{1}' existiert bereits",
    "error.required": "{0} ist erforderlich",
    "error.tooLong": "{0} darf höchstens {1} Zeichen lang sein",
    "error.range": "{0} muss zwischen {1} und {2} liegen",
    "error.invalidId": "{0} '{1}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
    "error.invalidFlagName": "Flag-Name '{0}' ist ungültig (1-128 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidAttribute": "Attributname '{0}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-')",
    "error.invalidPair": "'{0}' ist kein Attribut (Name=Wert)",
    "error.tooManyLabels": "Höchstens {0} Labels sind erlaubt",
    "error.tooManyValues": "{0}: höchstens {1} Einträge sind erlaubt",
    "error.singleValue": "Der Operator '{0}' vergleicht mit genau einem Wert",
    "error.booleanVariations": "Ein boolesches Flag hat genau die Varianten 'true' und 'false'",
    "error.variationCount": "Ein Flag hat 2 bis {0} Varianten",
    "error.variationType": "Variante '{0}' ist kein Wert vom Typ {1}",
    "error.duplicateVariation": "Variante '{0}' ist doppelt aufgeführt",
    "error.unknownVariation": "{0} '{1}' ist keine Variante des Flags",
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
    "error.tooManyFlags": "Höchstens {0} Flags können auf einmal ausgewertet werden",
    // ── rule ───────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} mit dem Namen '{1}' existiert bereits",
    "rule.flagNameExists": "Serviceinstanz '{0}' hat bereits ein Flag '{1}'",
    "rule.flagArchived": "Flag '{0}' ist archiviert: stellen Sie es vor einer Änderung wieder her",
    "rule.flagNotArchived": "Flag '{0}' ist nicht archiviert",
    "rule.variationInUse": "Variante '{0}' wird von Regel '{1}' ausgeliefert",
    "rule.copySameInstance": "Ein Flag wird in eine andere Serviceinstanz kopiert",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Serviceinstanzen: Demo-Inhalte benötigen einen leeren Mandanten",
    "rule.lockSelf": "Sie können Ihr eigenes Konto nicht sperren",
    "rule.deleteSelf": "Sie können Ihr eigenes Konto nicht löschen",
    "rule.lastAdmin": "Der letzte Administrator kann nicht entfernt, gesperrt oder um den Admin-Scope gebracht werden",
    "rule.adminRoleScopes": "Die Scopes der eingebauten Rolle Administrator können nicht geändert werden",
    "rule.builtInRole": "Die eingebaute Rolle '{0}' kann nicht gelöscht werden",
    "rule.roleInUse": "Rolle '{0}' ist noch {1} Benutzern zugeordnet",
    "rule.noAdminLeft": "Ohne den Admin-Scope der Rolle '{0}' bliebe kein Administrator übrig",
    // ── auth ───────────────────────────────────────────────────────────────────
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
    // ── notification ───────────────────────────────────────────────────────────
    "notification.flagExpired": "Flag '{0}' ist abgelaufen",
    "notification.flagExpiredText": "Das temporäre Flag von '{1}' ist am {2} abgelaufen. Entfernen Sie es aus dem Code und archivieren Sie es.",
    "notification.flagExpiring": "Flag '{0}' läuft bald ab",
    "notification.flagExpiringText": "Das temporäre Flag von '{1}' läuft am {2} ab.",
    "notification.flagUnused": "Flag '{0}' wird nicht ausgewertet",
    "notification.flagUnusedText": "Das eingeschaltete Flag von '{1}' wurde seit {2} Tagen nicht ausgewertet. Wird es noch verwendet?",
    "notification.change": "{0}: {1}",
    "notification.changeText": "{0} durch {1}",
    "notification.lockedUser": "Benutzer '{0}' ist gesperrt",
    "notification.lockedUserText": "Das Konto ist gesperrt; entsperren Sie es in der Administration.",
    "notification.failedLogins": "{0} fehlgeschlagene Anmeldungen in den letzten 24 Stunden",
    "notification.failedLoginsText": "Prüfen Sie das Audit-Protokoll auf Angriffe oder vergessene Kennwörter.",
    "change.flag.created": "Flag angelegt",
    "change.flag.updated": "Flag geändert",
    "change.flag.deleted": "Flag gelöscht",
    "change.flag.enabled": "Flag eingeschaltet",
    "change.flag.disabled": "Flag ausgeschaltet",
    "change.flag.archived": "Flag archiviert",
    "change.flag.restored": "Flag wiederhergestellt",
    "change.flag.copied": "Flag kopiert",
    "change.rule.created": "Regel angelegt",
    "change.rule.updated": "Regel geändert",
    "change.rule.deleted": "Regel gelöscht",
    "change.instance.created": "Serviceinstanz angelegt",
    "change.instance.updated": "Serviceinstanz geändert",
    "change.instance.deleted": "Serviceinstanz gelöscht",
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
  assert(renderMessage("fr", "error.notFound", ["@term.flag", "f1"]) == "Flag 'f1' not found");
  assert(renderMessage("de", "error.notFound", ["@term.instance", "i1"]) == "Serviceinstanz 'i1' wurde nicht gefunden");
  assert(renderMessage("de", "rule.flagNameExists", ["shop", "dark-mode"])
      == "Serviceinstanz 'shop' hat bereits ein Flag 'dark-mode'");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
