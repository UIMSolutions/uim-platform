/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.asset" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.analytics.domain.exceptions.messages;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    "term.file": "File",
    "field.fileId": "File ID",
    "field.fileName": "File name",
    "field.folder": "Folder",
    "error.invalidFileName": "'{0}' is not a valid file name",
    "error.invalidFolder": "'{0}' is not a valid folder",
    "error.fileEncoding": "The file name, folder and description must be valid UTF-8",
    "error.fileEmpty": "The file is empty",
    "error.fileTooLarge": "The file has {0} bytes; at most {1} bytes are allowed",
    "rule.fileNotOwner": "Only the uploader or an administrator may delete '{0}'",
    // ── term ────────────────────────────────────────────────────────────────────
    "term.tenant": "Tenant",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── field ───────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.adminPassword": "Administrator password",
    "field.adminUser": "Administrator",
    "field.contactEmail": "Contact e-mail",
    "field.date": "Date",
    "field.description": "Description",
    "field.details": "Details",
    "field.displayName": "Display name",
    "field.email": "E-mail",
    "field.eventType": "Event",
    "field.language": "Language",
    "field.maxUsers": "Max. users",
    "field.message": "Message",
    "field.name": "Name",
    "field.password": "Password",
    "field.plan": "Plan",
    "field.query": "Search term",
    "field.roleId": "Role",
    "field.scopes": "Scopes",
    "field.status": "Status",
    "field.subject": "Subject",
    "field.tenant": "Tenant",
    "field.user": "User",
    "field.userId": "User",
    "field.userName": "User name",
    "field.value": "Value",
    // ── error ───────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' not found",
    "error.exists": "{0} '{1}' already exists",
    "error.required": "{0} is required",
    "error.tooLong": "{0} must not be longer than {1} characters",
    "error.tooLarge": "{0} must not be larger than {1} bytes",
    "error.range": "{0} must be between {1} and {2}",
    "error.invalidId": "{0} '{1}' is invalid (1-64 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidValue": "Invalid value for {0}: '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or timestamp",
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
    // ── rule ────────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} with the name '{1}' already exists",
    "rule.quotaUsers": "The plan of tenant '{0}' allows {1} users",
    "rule.providerOnly": "Tenants are managed in the provider tenant '{0}'",
    "rule.providerTenant": "The provider tenant '{0}' cannot be registered, suspended or offboarded",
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
    "auth.samePassword": "The new password must differ from the current one",
    "auth.loginDisabled": "The built-in login is disabled (authMode is not 'jwt')",
    "auth.approuter": "Login is handled by the approuter (XSUAA)",
    "auth.tokenRequired": "A valid bearer token of the built-in login is required",
    "auth.tokensNeedJwt": "Tokens need authMode 'jwt'",
    "auth.userLocked": "The account of '{0}' is locked",
    "auth.tenantSuspended": "Tenant '{0}' is suspended",
    // ── notification ────────────────────────────────────────────────────────────
    "notification.quota": "Quota of {0} nearly used up",
    "notification.quotaText": "{1} of {2} used in plan {0}.",
    "notification.suspendedTenant": "Tenant '{0}' is suspended",
    "notification.suspendedTenantText": "Its users cannot log in until it is resumed.",
    "notification.change": "{0}: {1}",
    "notification.changeText": "By {0}",
    "notification.lockedUser": "User '{0}' is locked",
    "notification.lockedUserText": "The account is locked; unlock it in the administration.",
    "notification.failedLogins": "{0} failed logins in the last 24 hours",
    "notification.failedLoginsText": "Check the audit log for attacks or forgotten passwords.",
    // ── misc ────────────────────────────────────────────────────────────────────
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.users": "users",
    // ── analytics ──────────────────────────────────────────────────────────────
    "term.connection": "Connection",
    "term.asset": "Asset",
    "field.connectionId": "Connection",
    "field.connectionType": "Connection type",
    "field.mode": "Mode",
    "field.authentication": "Authentication",
    "field.sourceSystem": "Source system",
    "field.url": "Address",
    "field.technicalUser": "Technical user",
    "field.defaultSchema": "Default schema",
    "field.lastCheckedAt": "Last check",
    "field.lastError": "Last problem",
    "field.kind": "Kind",
    "field.visibility": "Visibility",
    "field.dimensions": "Dimensions",
    "field.measures": "Measures",
    "field.tags": "Tags",
    "field.version": "Version",
    "field.publishedAt": "Published at",
    "field.publishedBy": "Published by",
    "field.maxConnections": "Max. connections",
    "field.maxAssets": "Max. assets",
    "error.controlCharacters": "{0} must not contain control characters",
    "error.invalidAddress": "{0} '{1}' is not a valid address (allowed: {2})",
    "error.tooMany": "{0}: at most {1} entries are allowed",
    "error.duplicateLabels": "{0} contain empty or duplicate entries",
    "rule.fileLive": "Connection '{0}': uploaded files can only be imported, not queried live",
    "rule.connectionInUse": "Connection '{0}' is still used by {1} assets",
    "rule.connectionNotUsable": "Asset '{0}' cannot be published: connection '{1}' is not active",
    "rule.assetWithoutMeasures": "Asset '{0}' needs at least one measure to be published",
    "rule.publishArchived": "Asset '{0}' is archived; restore it before publishing",
    "rule.notPublished": "Asset '{0}' is not published",
    "rule.alreadyArchived": "Asset '{0}' is already archived",
    "rule.notArchived": "Asset '{0}' is not archived",
    "rule.archivedReadOnly": "Asset '{0}' is archived and cannot be changed",
    "rule.deletePublished": "Asset '{0}' is published; unpublish it first (or ask an administrator)",
    "rule.quotaConnections": "Tenant '{0}' may have at most {1} connections",
    "rule.quotaAssets": "Tenant '{0}' may have at most {1} assets",
    "rule.seedNotEmpty": "Tenant '{0}' already has content; demo data is only created in an empty tenant",
    "check.inactive": "Connection '{0}' is switched off",
    "check.noAddress": "Connection '{0}' has no address",
    "check.noCredential": "Connection '{0}' needs a technical user",
    "check.jdbcUrl": "Connection '{0}': SQL connections need a JDBC address (jdbc:…)",
    "check.failed": "{0}",
    "notification.connectionError": "Connection '{0}' fails",
    "notification.connectionErrorText": "Check the address and the credential of the connection.",
    "notification.unusableAsset": "Published asset '{0}' has no working connection",
    "notification.unusableAssetText": "Connection '{0}' is not active; its viewers see no data.",
    "notification.staleDrafts": "{0} of your drafts were not changed for a long time",
    "notification.staleDraftsText": "Unchanged for more than {0} days: publish, archive or delete them.",
    "change.connection.created": "Connection created",
    "change.connection.updated": "Connection changed",
    "change.connection.deleted": "Connection deleted",
    "change.connection.check.failed": "Connection check failed",
    "change.asset.created": "Asset created",
    "change.asset.updated": "Asset changed",
    "change.asset.deleted": "Asset deleted",
    "change.asset.published": "Asset published",
    "change.asset.unpublished": "Asset unpublished",
    "change.asset.archived": "Asset archived",
    "change.asset.restored": "Asset restored",
    "enum.active": "active",
    "enum.inactive": "inactive",
    "enum.error": "error",
    "enum.draft": "draft",
    "enum.published": "published",
    "enum.archived": "archived",
    "enum.suspended": "suspended",
    "quota.connections": "connections",
    "quota.assets": "assets",
  ];

  german = [
    "term.file": "Datei",
    "field.fileId": "Datei-ID",
    "field.fileName": "Dateiname",
    "field.folder": "Ordner",
    "error.invalidFileName": "'{0}' ist kein gültiger Dateiname",
    "error.invalidFolder": "'{0}' ist kein gültiger Ordner",
    "error.fileEncoding": "Dateiname, Ordner und Beschreibung müssen gültiges UTF-8 sein",
    "error.fileEmpty": "Die Datei ist leer",
    "error.fileTooLarge": "Die Datei hat {0} Bytes; erlaubt sind höchstens {1} Bytes",
    "rule.fileNotOwner": "Nur der Hochladende oder ein Administrator darf '{0}' löschen",
    // ── term ────────────────────────────────────────────────────────────────────
    "term.tenant": "Mandant",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    // ── field ───────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.adminPassword": "Administrator-Kennwort",
    "field.adminUser": "Administrator",
    "field.contactEmail": "Kontakt-E-Mail",
    "field.date": "Datum",
    "field.description": "Beschreibung",
    "field.details": "Details",
    "field.displayName": "Anzeigename",
    "field.email": "E-Mail",
    "field.eventType": "Ereignis",
    "field.language": "Sprache",
    "field.maxUsers": "Max. Benutzer",
    "field.message": "Nachricht",
    "field.name": "Name",
    "field.password": "Kennwort",
    "field.plan": "Plan",
    "field.query": "Suchbegriff",
    "field.roleId": "Rolle",
    "field.scopes": "Scopes",
    "field.status": "Status",
    "field.subject": "Betreff",
    "field.tenant": "Mandant",
    "field.user": "Benutzer",
    "field.userId": "Benutzer",
    "field.userName": "Benutzername",
    "field.value": "Wert",
    // ── error ───────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' wurde nicht gefunden",
    "error.exists": "{0} '{1}' existiert bereits",
    "error.required": "{0} ist erforderlich",
    "error.tooLong": "{0} darf höchstens {1} Zeichen lang sein",
    "error.tooLarge": "{0} darf höchstens {1} Bytes groß sein",
    "error.range": "{0} muss zwischen {1} und {2} liegen",
    "error.invalidId": "{0} '{1}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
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
    // ── rule ────────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} mit dem Namen '{1}' existiert bereits",
    "rule.quotaUsers": "Der Plan des Mandanten '{0}' erlaubt {1} Benutzer",
    "rule.providerOnly": "Mandanten werden im Provider-Mandanten '{0}' verwaltet",
    "rule.providerTenant": "Der Provider-Mandant '{0}' kann nicht registriert, gesperrt oder entfernt werden",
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
    "auth.samePassword": "Das neue Kennwort muss sich vom aktuellen unterscheiden",
    "auth.loginDisabled": "Die eingebaute Anmeldung ist ausgeschaltet (authMode ist nicht 'jwt')",
    "auth.approuter": "Die Anmeldung erfolgt über den Approuter (XSUAA)",
    "auth.tokenRequired": "Ein gültiges Bearer-Token der eingebauten Anmeldung ist erforderlich",
    "auth.tokensNeedJwt": "Tokens erfordern authMode 'jwt'",
    "auth.userLocked": "Das Konto von '{0}' ist gesperrt",
    "auth.tenantSuspended": "Mandant '{0}' ist gesperrt",
    // ── notification ────────────────────────────────────────────────────────────
    "notification.quota": "Kontingent für {0} fast ausgeschöpft",
    "notification.quotaText": "{1} von {2} im Plan {0} verwendet.",
    "notification.suspendedTenant": "Mandant '{0}' ist gesperrt",
    "notification.suspendedTenantText": "Seine Benutzer können sich erst nach der Freigabe wieder anmelden.",
    "notification.change": "{0}: {1}",
    "notification.changeText": "Von {0}",
    "notification.lockedUser": "Benutzer '{0}' ist gesperrt",
    "notification.lockedUserText": "Das Konto ist gesperrt; entsperren Sie es in der Administration.",
    "notification.failedLogins": "{0} fehlgeschlagene Anmeldungen in den letzten 24 Stunden",
    "notification.failedLoginsText": "Prüfen Sie das Audit-Protokoll auf Angriffe oder vergessene Kennwörter.",
    // ── misc ────────────────────────────────────────────────────────────────────
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.users": "Benutzer",
    // ── analytics ──────────────────────────────────────────────────────────────
    "term.connection": "Verbindung",
    "term.asset": "Asset",
    "field.connectionId": "Verbindung",
    "field.connectionType": "Verbindungstyp",
    "field.mode": "Modus",
    "field.authentication": "Authentifizierung",
    "field.sourceSystem": "Quellsystem",
    "field.url": "Adresse",
    "field.technicalUser": "Technischer Benutzer",
    "field.defaultSchema": "Standardschema",
    "field.lastCheckedAt": "Letzte Prüfung",
    "field.lastError": "Letztes Problem",
    "field.kind": "Art",
    "field.visibility": "Sichtbarkeit",
    "field.dimensions": "Dimensionen",
    "field.measures": "Kennzahlen",
    "field.tags": "Schlagwörter",
    "field.version": "Version",
    "field.publishedAt": "Veröffentlicht am",
    "field.publishedBy": "Veröffentlicht von",
    "field.maxConnections": "Max. Verbindungen",
    "field.maxAssets": "Max. Assets",
    "error.controlCharacters": "{0} darf keine Steuerzeichen enthalten",
    "error.invalidAddress": "{0} '{1}' ist keine gültige Adresse (erlaubt: {2})",
    "error.tooMany": "{0}: höchstens {1} Einträge sind erlaubt",
    "error.duplicateLabels": "{0} enthalten leere oder doppelte Einträge",
    "rule.fileLive": "Verbindung '{0}': hochgeladene Dateien können nur importiert, nicht live abgefragt werden",
    "rule.connectionInUse": "Die Verbindung '{0}' wird noch von {1} Assets verwendet",
    "rule.connectionNotUsable": "Das Asset '{0}' kann nicht veröffentlicht werden: die Verbindung '{1}' ist nicht aktiv",
    "rule.assetWithoutMeasures": "Das Asset '{0}' braucht zum Veröffentlichen mindestens eine Kennzahl",
    "rule.publishArchived": "Das Asset '{0}' ist archiviert; stellen Sie es vor dem Veröffentlichen wieder her",
    "rule.notPublished": "Das Asset '{0}' ist nicht veröffentlicht",
    "rule.alreadyArchived": "Das Asset '{0}' ist bereits archiviert",
    "rule.notArchived": "Das Asset '{0}' ist nicht archiviert",
    "rule.archivedReadOnly": "Das Asset '{0}' ist archiviert und kann nicht geändert werden",
    "rule.deletePublished": "Das Asset '{0}' ist veröffentlicht; nehmen Sie die Veröffentlichung zuerst zurück (oder fragen Sie einen Administrator)",
    "rule.quotaConnections": "Der Mandant '{0}' darf höchstens {1} Verbindungen haben",
    "rule.quotaAssets": "Der Mandant '{0}' darf höchstens {1} Assets haben",
    "rule.seedNotEmpty": "Der Mandant '{0}' hat bereits Inhalte; Demodaten werden nur in einem leeren Mandanten angelegt",
    "check.inactive": "Die Verbindung '{0}' ist ausgeschaltet",
    "check.noAddress": "Die Verbindung '{0}' hat keine Adresse",
    "check.noCredential": "Die Verbindung '{0}' braucht einen technischen Benutzer",
    "check.jdbcUrl": "Verbindung '{0}': SQL-Verbindungen brauchen eine JDBC-Adresse (jdbc:…)",
    "check.failed": "{0}",
    "notification.connectionError": "Die Verbindung '{0}' schlägt fehl",
    "notification.connectionErrorText": "Prüfen Sie die Adresse und die Anmeldedaten der Verbindung.",
    "notification.unusableAsset": "Das veröffentlichte Asset '{0}' hat keine funktionierende Verbindung",
    "notification.unusableAssetText": "Die Verbindung '{0}' ist nicht aktiv; Betrachter sehen keine Daten.",
    "notification.staleDrafts": "{0} Ihrer Entwürfe wurden lange nicht geändert",
    "notification.staleDraftsText": "Seit mehr als {0} Tagen unverändert: veröffentlichen, archivieren oder löschen Sie sie.",
    "change.connection.created": "Verbindung angelegt",
    "change.connection.updated": "Verbindung geändert",
    "change.connection.deleted": "Verbindung gelöscht",
    "change.connection.check.failed": "Verbindungsprüfung fehlgeschlagen",
    "change.asset.created": "Asset angelegt",
    "change.asset.updated": "Asset geändert",
    "change.asset.deleted": "Asset gelöscht",
    "change.asset.published": "Asset veröffentlicht",
    "change.asset.unpublished": "Veröffentlichung zurückgenommen",
    "change.asset.archived": "Asset archiviert",
    "change.asset.restored": "Asset wiederhergestellt",
    "enum.active": "aktiv",
    "enum.inactive": "inaktiv",
    "enum.error": "Fehler",
    "enum.draft": "Entwurf",
    "enum.published": "veröffentlicht",
    "enum.archived": "archiviert",
    "enum.suspended": "gesperrt",
    "quota.connections": "Verbindungen",
    "quota.assets": "Assets",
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

/// A stored message (key and arguments in one text, e.g. the
/// problem of a connection check), rendered later in the reader's language.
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
  assert(renderMessage("fr", "error.notFound", ["@term.asset", "ZX"]) == "Asset 'ZX' not found");
  assert(renderMessage("de", "error.notFound", ["@term.connection", "j1"]) == "Verbindung 'j1' wurde nicht gefunden");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  auto stored = encodeMessage("check.noAddress", "HANA");
  assert(decodeMessage("en", stored) == "Connection 'HANA' has no address" && decodeMessage("de", stored) == "Die Verbindung 'HANA' hat keine Adresse");
  assert(decodeMessage("de", "plain text") == "plain text" && decodeMessage("en", "") == "");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
