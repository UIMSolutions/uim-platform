/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.queue" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.print.domain.exceptions.messages;

import uim.platform.print;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    // ── terms (resources) ──────────────────────────────────────────────────
    "term.queue": "Print queue",
    "term.printer": "Printer",
    "term.document": "Document",
    "term.client": "Print client",
    "term.task": "Print task",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── fields ─────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.checksum": "Checksum",
    "field.clientId": "Print client",
    "field.clientVersion": "Client version",
    "field.content": "Content",
    "field.copies": "Copies",
    "field.costCenter": "Cost center",
    "field.date": "Date",
    "field.description": "Description",
    "field.details": "Details",
    "field.displayName": "Display name",
    "field.documentId": "Document",
    "field.errorMessage": "Error message",
    "field.eventType": "Event type",
    "field.expiresAt": "Expires at",
    "field.fileName": "File name",
    "field.format": "Format",
    "field.host": "Host",
    "field.hostName": "Host name",
    "field.ipAddress": "IP address",
    "field.jobName": "Job name",
    "field.language": "Language",
    "field.location": "Location",
    "field.maxRetries": "Maximum retries",
    "field.message": "Message",
    "field.mimeType": "MIME type",
    "field.model": "Model",
    "field.name": "Name",
    "field.osType": "Operating system",
    "field.osVersion": "OS version",
    "field.paperFormat": "Paper format",
    "field.password": "Password",
    "field.port": "Port",
    "field.printerId": "Printer",
    "field.priority": "Priority",
    "field.protocol": "Protocol",
    "field.queueId": "Print queue",
    "field.queueName": "Printer queue name",
    "field.retentionDays": "Retention (days)",
    "field.roleId": "Role",
    "field.senderApplication": "Sending application",
    "field.status": "Status",
    "field.storageUri": "Storage URI",
    "field.subject": "Subject",
    "field.supportedFormats": "Supported formats",
    "field.supportedPaperFormats": "Supported paper formats",
    "field.tenant": "Tenant",
    "field.tray": "Tray",
    "field.userId": "User",
    "field.userName": "User name",
    "field.value": "Value",
    "field.vendor": "Vendor",
    // ── input errors ───────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' not found",
    "error.exists": "{0} '{1}' already exists",
    "error.required": "{0} is required",
    "error.tooLong": "{0} must not exceed {1} characters",
    "error.range": "{0} must be between {1} and {2}",
    "error.invalidId": "{0} '{1}' is invalid (1-64 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidValue": "Invalid {0} '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or date-time",
    "error.invalidHost": "{0} '{1}' is not a valid host name or address",
    "error.invalidMimeType": "MIME type '{0}' is invalid (expected type/subtype, e.g. application/pdf)",
    "error.invalidFileName": "File name '{0}' must not contain path separators or control characters",
    "error.invalidBase64": "The document content is not valid Base64",
    "error.documentTooLarge": "The document exceeds {0} bytes",
    "error.documentSource": "A document needs a content (Base64) or a storage URI",
    "error.invalidEmail": "E-mail '{0}' is not valid",
    "error.immutable": "'{0}' of '{1}' cannot be changed",
    "error.unknownScope": "Unknown scope '{0}' (allowed: {1})",
    "error.missingScope": "Missing scope '{0}'",
    "error.notOwner": "Only the owner or a user with scope '{0}' may do this",
    "error.reportedStatus": "Status '{0}' cannot be reported (allowed: {1})",
    "error.roleScopes": "A role needs at least one scope",
    "error.userRoles": "A user needs at least one role",
    "error.passwordLength": "The password must have at least {0} characters",
    "error.passwordDigits": "The password must not consist of digits only",
    "error.passwordLong": "The password is too long",
    "error.requestJson": "The request body is not valid JSON",
    "error.requestObject": "The request body must be a JSON object",
    // ── business rules ─────────────────────────────────────────────────────
    "rule.queueInactive": "Print queue '{0}' is inactive and accepts no tasks",
    "rule.noDefaultQueue": "No print queue given and the tenant has no default queue",
    "rule.documentExpired": "Document '{0}' has expired",
    "rule.colorUnsupported": "Printer '{0}' cannot print in color",
    "rule.duplexUnsupported": "Printer '{0}' cannot print on both sides",
    "rule.formatUnsupported": "Printer '{0}' does not support the format '{1}'",
    "rule.transition": "A print task cannot change from '{0}' to '{1}'",
    "rule.taskNotEditable": "Print task '{0}' is {1}: only pending tasks can be changed",
    "rule.retryLimit": "Print task '{0}' has reached the retry limit of {1}",
    "rule.queueHasOpenTasks": "Print queue '{0}' still has {1} open tasks",
    "rule.printerInUse": "Printer '{0}' is still used by {1} print queues",
    "rule.clientInUse": "Print client '{0}' still serves {1} printers",
    "rule.documentInUse": "Document '{0}' is still used by {1} open print tasks",
    "rule.taskNotOfClient": "Print task '{0}' is not assigned to this print client",
    "rule.seedNotEmpty": "Tenant '{0}' already has print queues: demo content needs an empty tenant",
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
    "auth.clientToken": "A valid print client token is required",
  ];
  german = [
    "term.queue": "Druckwarteschlange",
    "term.printer": "Drucker",
    "term.document": "Dokument",
    "term.client": "Druckclient",
    "term.task": "Druckauftrag",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    "field.id": "ID",
    "field.checksum": "Prüfsumme",
    "field.clientId": "Druckclient",
    "field.clientVersion": "Client-Version",
    "field.content": "Inhalt",
    "field.copies": "Exemplare",
    "field.costCenter": "Kostenstelle",
    "field.date": "Datum",
    "field.description": "Beschreibung",
    "field.details": "Details",
    "field.displayName": "Anzeigename",
    "field.documentId": "Dokument",
    "field.errorMessage": "Fehlermeldung",
    "field.eventType": "Ereignisart",
    "field.expiresAt": "Läuft ab am",
    "field.fileName": "Dateiname",
    "field.format": "Format",
    "field.host": "Host",
    "field.hostName": "Hostname",
    "field.ipAddress": "IP-Adresse",
    "field.jobName": "Auftragsname",
    "field.language": "Sprache",
    "field.location": "Standort",
    "field.maxRetries": "Maximale Wiederholungen",
    "field.message": "Meldung",
    "field.mimeType": "MIME-Typ",
    "field.model": "Modell",
    "field.name": "Name",
    "field.osType": "Betriebssystem",
    "field.osVersion": "BS-Version",
    "field.paperFormat": "Papierformat",
    "field.password": "Kennwort",
    "field.port": "Port",
    "field.printerId": "Drucker",
    "field.priority": "Priorität",
    "field.protocol": "Protokoll",
    "field.queueId": "Druckwarteschlange",
    "field.queueName": "Warteschlangenname am Drucker",
    "field.retentionDays": "Aufbewahrung (Tage)",
    "field.roleId": "Rolle",
    "field.senderApplication": "Sendende Anwendung",
    "field.status": "Status",
    "field.storageUri": "Speicher-URI",
    "field.subject": "Objekt",
    "field.supportedFormats": "Unterstützte Formate",
    "field.supportedPaperFormats": "Unterstützte Papierformate",
    "field.tenant": "Mandant",
    "field.tray": "Fach",
    "field.userId": "Benutzer",
    "field.userName": "Benutzername",
    "field.value": "Wert",
    "field.vendor": "Hersteller",
    "error.notFound": "{0} '{1}' wurde nicht gefunden",
    "error.exists": "{0} '{1}' existiert bereits",
    "error.required": "{0} ist erforderlich",
    "error.tooLong": "{0} darf höchstens {1} Zeichen lang sein",
    "error.range": "{0} muss zwischen {1} und {2} liegen",
    "error.invalidId": "{0} '{1}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
    "error.invalidHost": "{0} '{1}' ist kein gültiger Hostname und keine gültige Adresse",
    "error.invalidMimeType": "MIME-Typ '{0}' ist ungültig (erwartet: Typ/Untertyp, z. B. application/pdf)",
    "error.invalidFileName": "Dateiname '{0}' darf keine Pfadtrenner oder Steuerzeichen enthalten",
    "error.invalidBase64": "Der Dokumentinhalt ist kein gültiges Base64",
    "error.documentTooLarge": "Das Dokument überschreitet {0} Bytes",
    "error.documentSource": "Ein Dokument benötigt einen Inhalt (Base64) oder eine Speicher-URI",
    "error.invalidEmail": "E-Mail-Adresse '{0}' ist ungültig",
    "error.immutable": "'{0}' von '{1}' kann nicht geändert werden",
    "error.unknownScope": "Unbekannter Scope '{0}' (erlaubt: {1})",
    "error.missingScope": "Fehlende Berechtigung (Scope) '{0}'",
    "error.notOwner": "Nur der Eigentümer oder ein Benutzer mit dem Scope '{0}' darf das",
    "error.reportedStatus": "Status '{0}' kann nicht gemeldet werden (erlaubt: {1})",
    "error.roleScopes": "Eine Rolle benötigt mindestens einen Scope",
    "error.userRoles": "Ein Benutzer benötigt mindestens eine Rolle",
    "error.passwordLength": "Das Kennwort muss mindestens {0} Zeichen lang sein",
    "error.passwordDigits": "Das Kennwort darf nicht nur aus Ziffern bestehen",
    "error.passwordLong": "Das Kennwort ist zu lang",
    "error.requestJson": "Der Request-Body ist kein gültiges JSON",
    "error.requestObject": "Der Request-Body muss ein JSON-Objekt sein",
    "rule.queueInactive": "Druckwarteschlange '{0}' ist inaktiv und nimmt keine Aufträge an",
    "rule.noDefaultQueue": "Keine Druckwarteschlange angegeben und der Mandant hat keine Standardwarteschlange",
    "rule.documentExpired": "Dokument '{0}' ist abgelaufen",
    "rule.colorUnsupported": "Drucker '{0}' kann nicht farbig drucken",
    "rule.duplexUnsupported": "Drucker '{0}' kann nicht beidseitig drucken",
    "rule.formatUnsupported": "Drucker '{0}' unterstützt das Format '{1}' nicht",
    "rule.transition": "Ein Druckauftrag kann nicht von '{0}' nach '{1}' wechseln",
    "rule.taskNotEditable": "Druckauftrag '{0}' ist {1}: nur wartende Aufträge können geändert werden",
    "rule.retryLimit": "Druckauftrag '{0}' hat die Grenze von {1} Wiederholungen erreicht",
    "rule.queueHasOpenTasks": "Druckwarteschlange '{0}' hat noch {1} offene Aufträge",
    "rule.printerInUse": "Drucker '{0}' wird noch von {1} Druckwarteschlangen verwendet",
    "rule.clientInUse": "Druckclient '{0}' bedient noch {1} Drucker",
    "rule.documentInUse": "Dokument '{0}' wird noch von {1} offenen Druckaufträgen verwendet",
    "rule.taskNotOfClient": "Druckauftrag '{0}' ist diesem Druckclient nicht zugeordnet",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Druckwarteschlangen: Demo-Inhalte benötigen einen leeren Mandanten",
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
    "auth.clientToken": "Ein gültiges Token des Druckclients ist erforderlich",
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
  assert(renderMessage("fr", "error.notFound", ["@term.task", "t1"]) == "Print task 't1' not found");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
