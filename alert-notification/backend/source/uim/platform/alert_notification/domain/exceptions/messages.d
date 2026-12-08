/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.instance" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.alert_notification.domain.exceptions.messages;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    // ── term ──────────────────────────────────────────────────────────────────
    "term.plan": "Service plan",
    "term.instance": "Service instance",
    "term.binding": "Service binding",
    "term.accessRule": "Access rule",
    "term.backup": "Backup",
    "term.cacheEntry": "Key",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── field ─────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.action": "Action",
    "field.address": "Address",
    "field.appName": "Application",
    "field.backupEnabled": "Scheduled backups",
    "field.backupId": "Backup",
    "field.backupIntervalHours": "Backup interval (h)",
    "field.backupRetentionDays": "Backup retention (days)",
    "field.bindingId": "Binding",
    "field.cidr": "CIDR block",
    "field.code": "Code",
    "field.date": "Date",
    "field.description": "Description",
    "field.details": "Details",
    "field.displayName": "Display name",
    "field.email": "E-mail",
    "field.entryId": "Entry",
    "field.entryType": "Type",
    "field.eventType": "Event type",
    "field.expiresAt": "Expiry",
    "field.haEnabled": "High availability",
    "field.haSupported": "High availability",
    "field.hyperscaler": "Hyperscaler",
    "field.hyperscalers": "Hyperscalers",
    "field.instanceId": "Instance",
    "field.key": "Key",
    "field.language": "Language",
    "field.maxBindings": "Max. bindings",
    "field.maxConnections": "Max. connections",
    "field.maxMemoryPolicy": "Eviction policy",
    "field.memoryMb": "Memory (MB)",
    "field.message": "Message",
    "field.name": "Name",
    "field.notifyKeyspaceEvents": "Keyspace events",
    "field.password": "Password",
    "field.persistenceMode": "Persistence",
    "field.persistenceSupported": "Persistence",
    "field.planId": "Plan",
    "field.priority": "Priority",
    "field.redisVersion": "Redis version",
    "field.region": "Region",
    "field.roleId": "Role",
    "field.ruleId": "Rule",
    "field.scopes": "Scopes",
    "field.sizeBytes": "Size",
    "field.status": "Status",
    "field.statusMessage": "Status message",
    "field.subject": "Subject",
    "field.tenant": "Tenant",
    "field.tier": "Tier",
    "field.timeoutSeconds": "Idle timeout (s)",
    "field.tlsEnabled": "TLS",
    "field.ttlSeconds": "TTL (s)",
    "field.userId": "User",
    "field.userName": "User name",
    "field.username": "User name",
    "field.value": "Value",
    // ── error ─────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' not found",
    "error.exists": "{0} '{1}' already exists",
    "error.required": "{0} is required",
    "error.tooLong": "{0} must not be longer than {1} characters",
    "error.range": "{0} must be between {1} and {2}",
    "error.invalidId": "{0} '{1}' is invalid (1-64 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidValue": "Invalid value for {0}: '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or timestamp",
    "error.invalidCode": "{0} '{1}' is invalid (1-16 characters: upper case letters, digits, '_', '-'; starting with a letter)",
    "error.invalidName": "{0} '{1}' is invalid (1-63 characters: lower case letters, digits, '-'; starting with a letter, not ending with '-')",
    "error.invalidRegion": "Region '{0}' is invalid (2-32 characters: lower case letters, digits, '-')",
    "error.invalidKey": "Key '{0}' is invalid (1-512 characters without blanks or control characters)",
    "error.invalidCidr": "'{0}' is not a CIDR block (e.g. 10.0.0.0/8 or 2001:db8::/32; host bits must be zero)",
    "error.invalidAddress": "'{0}' is not an IPv4 or IPv6 address",
    "error.invalidEmail": "E-mail address '{0}' is invalid",
    "error.valueTooLarge": "The value must not be larger than {0} bytes",
    "error.valueShape": "The value of a {0} must be JSON (an array for list, set and stream; an object for hash; an object of numeric scores for zset)",
    "error.setDuplicates": "A set must not contain the same member twice",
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
    // ── rule ──────────────────────────────────────────────────────────────────
    "rule.codeExists": "{0} with the code '{1}' already exists",
    "rule.nameExists": "{0} with the name '{1}' already exists",
    "rule.transition": "{0} '{1}' cannot change from '{2}' to '{3}'",
    "rule.planHyperscalers": "A service plan needs at least one hyperscaler",
    "rule.freePlanLimits": "A free plan has at most 1024 MB and no high availability",
    "rule.planInUse": "Service plan '{0}' is still used by {1} instances",
    "rule.planDeprecated": "Service plan '{0}' is deprecated and takes no new instances",
    "rule.planHyperscaler": "Service plan '{0}' is not offered on '{1}'",
    "rule.planMemory": "{0} MB exceed the memory of service plan '{1}' ({2} MB)",
    "rule.planConnections": "{0} connections exceed service plan '{1}' ({2})",
    "rule.planNoHa": "Service plan '{0}' does not support high availability",
    "rule.planNoPersistence": "Service plan '{0}' does not support persistence",
    "rule.planNoBackups": "Service plan '{0}' does not include backups",
    "rule.planRetention": "Service plan '{0}' keeps backups for at most {1} days",
    "rule.versionDowngrade": "Redis cannot be downgraded from {0} to {1}",
    "rule.instanceBusy": "Service instance '{0}' is {1}: its configuration cannot change now",
    "rule.instanceNotRunning": "Service instance '{0}' is {1}, not running",
    "rule.instanceDeleted": "Service instance '{0}' is deleted",
    "rule.instanceNotRemovable": "Service instance '{0}' is {1}: stop or deprovision it first",
    "rule.instanceHasBindings": "Service instance '{0}' still has {1} active bindings: revoke them first",
    "rule.memoryInUse": "Service instance '{0}' stores {1} KB: the memory cannot shrink below that",
    "rule.bindingLimit": "Service instance '{0}' already has {1} active bindings (limit of the plan)",
    "rule.bindingNotUsable": "Service binding '{0}' is {1}",
    "rule.expiryPast": "The expiry must be in the future",
    "rule.cidrExists": "The CIDR block '{0}' already has rule '{1}'",
    "rule.tooManyRules": "An instance has at most {0} access rules",
    "rule.keyExists": "Key '{0}' already exists in '{1}' (change it instead)",
    "rule.outOfMemory": "Out of memory in '{0}': the eviction policy '{1}' frees no room for the write",
    "rule.backupOpen": "Service instance '{0}' already has a backup in progress",
    "rule.backupRunning": "Backup '{0}' is running",
    "rule.backupNotRestorable": "Backup '{0}' is {1} or expired and cannot be restored",
    "rule.seedNotEmpty": "Tenant '{0}' already has plans or instances: demo content needs an empty tenant",
    "rule.lockSelf": "You cannot lock your own account",
    "rule.deleteSelf": "You cannot delete your own account",
    "rule.lastAdmin": "The last administrator cannot be removed, locked or lose the Admin scope",
    "rule.adminRoleScopes": "The scopes of the built-in Administrator role cannot be changed",
    "rule.builtInRole": "The built-in role '{0}' cannot be deleted",
    "rule.roleInUse": "Role '{0}' is still assigned to {1} users",
    "rule.noAdminLeft": "Without the Admin scope of role '{0}' no administrator would remain",
    // ── auth ──────────────────────────────────────────────────────────────────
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
    // ── term ──────────────────────────────────────────────────────────────────
    "term.plan": "Service-Plan",
    "term.instance": "Service-Instanz",
    "term.binding": "Service-Bindung",
    "term.accessRule": "Zugriffsregel",
    "term.backup": "Sicherung",
    "term.cacheEntry": "Schlüssel",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    // ── field ─────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.action": "Aktion",
    "field.address": "Adresse",
    "field.appName": "Anwendung",
    "field.backupEnabled": "Geplante Sicherungen",
    "field.backupId": "Sicherung",
    "field.backupIntervalHours": "Sicherungsintervall (h)",
    "field.backupRetentionDays": "Aufbewahrung der Sicherungen (Tage)",
    "field.bindingId": "Bindung",
    "field.cidr": "CIDR-Block",
    "field.code": "Kürzel",
    "field.date": "Datum",
    "field.description": "Beschreibung",
    "field.details": "Details",
    "field.displayName": "Anzeigename",
    "field.email": "E-Mail",
    "field.entryId": "Eintrag",
    "field.entryType": "Typ",
    "field.eventType": "Ereignisart",
    "field.expiresAt": "Ablauf",
    "field.haEnabled": "Hochverfügbarkeit",
    "field.haSupported": "Hochverfügbarkeit",
    "field.hyperscaler": "Hyperscaler",
    "field.hyperscalers": "Hyperscaler",
    "field.instanceId": "Instanz",
    "field.key": "Schlüssel",
    "field.language": "Sprache",
    "field.maxBindings": "Max. Bindungen",
    "field.maxConnections": "Max. Verbindungen",
    "field.maxMemoryPolicy": "Verdrängungsstrategie",
    "field.memoryMb": "Speicher (MB)",
    "field.message": "Meldung",
    "field.name": "Name",
    "field.notifyKeyspaceEvents": "Keyspace-Ereignisse",
    "field.password": "Kennwort",
    "field.persistenceMode": "Persistenz",
    "field.persistenceSupported": "Persistenz",
    "field.planId": "Plan",
    "field.priority": "Priorität",
    "field.redisVersion": "Redis-Version",
    "field.region": "Region",
    "field.roleId": "Rolle",
    "field.ruleId": "Regel",
    "field.scopes": "Scopes",
    "field.sizeBytes": "Größe",
    "field.status": "Status",
    "field.statusMessage": "Statusmeldung",
    "field.subject": "Objekt",
    "field.tenant": "Mandant",
    "field.tier": "Stufe",
    "field.timeoutSeconds": "Leerlauf-Timeout (s)",
    "field.tlsEnabled": "TLS",
    "field.ttlSeconds": "TTL (s)",
    "field.userId": "Benutzer",
    "field.userName": "Benutzername",
    "field.username": "Benutzername",
    "field.value": "Wert",
    // ── error ─────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' wurde nicht gefunden",
    "error.exists": "{0} '{1}' existiert bereits",
    "error.required": "{0} ist erforderlich",
    "error.tooLong": "{0} darf höchstens {1} Zeichen lang sein",
    "error.range": "{0} muss zwischen {1} und {2} liegen",
    "error.invalidId": "{0} '{1}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
    "error.invalidCode": "{0} '{1}' ist ungültig (1-16 Zeichen: Großbuchstaben, Ziffern, '_', '-'; beginnend mit Buchstabe)",
    "error.invalidName": "{0} '{1}' ist ungültig (1-63 Zeichen: Kleinbuchstaben, Ziffern, '-'; beginnend mit Buchstabe, nicht endend mit '-')",
    "error.invalidRegion": "Region '{0}' ist ungültig (2-32 Zeichen: Kleinbuchstaben, Ziffern, '-')",
    "error.invalidKey": "Schlüssel '{0}' ist ungültig (1-512 Zeichen ohne Leer- oder Steuerzeichen)",
    "error.invalidCidr": "'{0}' ist kein CIDR-Block (z. B. 10.0.0.0/8 oder 2001:db8::/32; Host-Bits müssen null sein)",
    "error.invalidAddress": "'{0}' ist keine IPv4- oder IPv6-Adresse",
    "error.invalidEmail": "E-Mail-Adresse '{0}' ist ungültig",
    "error.valueTooLarge": "Der Wert darf höchstens {0} Bytes groß sein",
    "error.valueShape": "Der Wert eines {0} muss JSON sein (ein Array für list, set und stream; ein Objekt für hash; ein Objekt numerischer Scores für zset)",
    "error.setDuplicates": "Ein Set darf kein Element doppelt enthalten",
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
    // ── rule ──────────────────────────────────────────────────────────────────
    "rule.codeExists": "{0} mit dem Kürzel '{1}' existiert bereits",
    "rule.nameExists": "{0} mit dem Namen '{1}' existiert bereits",
    "rule.transition": "{0} '{1}' kann nicht von '{2}' nach '{3}' wechseln",
    "rule.planHyperscalers": "Ein Service-Plan benötigt mindestens einen Hyperscaler",
    "rule.freePlanLimits": "Ein kostenloser Plan hat höchstens 1024 MB und keine Hochverfügbarkeit",
    "rule.planInUse": "Service-Plan '{0}' wird noch von {1} Instanzen verwendet",
    "rule.planDeprecated": "Service-Plan '{0}' ist veraltet und nimmt keine neuen Instanzen an",
    "rule.planHyperscaler": "Service-Plan '{0}' wird auf '{1}' nicht angeboten",
    "rule.planMemory": "{0} MB überschreiten den Speicher des Service-Plans '{1}' ({2} MB)",
    "rule.planConnections": "{0} Verbindungen überschreiten den Service-Plan '{1}' ({2})",
    "rule.planNoHa": "Service-Plan '{0}' unterstützt keine Hochverfügbarkeit",
    "rule.planNoPersistence": "Service-Plan '{0}' unterstützt keine Persistenz",
    "rule.planNoBackups": "Service-Plan '{0}' enthält keine Sicherungen",
    "rule.planRetention": "Service-Plan '{0}' bewahrt Sicherungen höchstens {1} Tage auf",
    "rule.versionDowngrade": "Redis kann nicht von {0} auf {1} herabgestuft werden",
    "rule.instanceBusy": "Service-Instanz '{0}' ist {1}: ihre Konfiguration kann jetzt nicht geändert werden",
    "rule.instanceNotRunning": "Service-Instanz '{0}' ist {1} und läuft nicht",
    "rule.instanceDeleted": "Service-Instanz '{0}' ist gelöscht",
    "rule.instanceNotRemovable": "Service-Instanz '{0}' ist {1}: zuerst stoppen oder deprovisionieren",
    "rule.instanceHasBindings": "Service-Instanz '{0}' hat noch {1} aktive Bindungen: zuerst widerrufen",
    "rule.memoryInUse": "Service-Instanz '{0}' speichert {1} KB: der Speicher kann nicht darunter verkleinert werden",
    "rule.bindingLimit": "Service-Instanz '{0}' hat bereits {1} aktive Bindungen (Grenze des Plans)",
    "rule.bindingNotUsable": "Service-Bindung '{0}' ist {1}",
    "rule.expiryPast": "Der Ablauf muss in der Zukunft liegen",
    "rule.cidrExists": "Für den CIDR-Block '{0}' gibt es bereits die Regel '{1}'",
    "rule.tooManyRules": "Eine Instanz hat höchstens {0} Zugriffsregeln",
    "rule.keyExists": "Schlüssel '{0}' existiert bereits in '{1}' (stattdessen ändern)",
    "rule.outOfMemory": "Kein Speicher in '{0}': die Verdrängungsstrategie '{1}' schafft keinen Platz für das Schreiben",
    "rule.backupOpen": "Für Service-Instanz '{0}' läuft bereits eine Sicherung",
    "rule.backupRunning": "Sicherung '{0}' läuft",
    "rule.backupNotRestorable": "Sicherung '{0}' ist {1} oder abgelaufen und kann nicht wiederhergestellt werden",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Pläne oder Instanzen: Demo-Inhalte benötigen einen leeren Mandanten",
    "rule.lockSelf": "Sie können Ihr eigenes Konto nicht sperren",
    "rule.deleteSelf": "Sie können Ihr eigenes Konto nicht löschen",
    "rule.lastAdmin": "Der letzte Administrator kann nicht entfernt, gesperrt oder um den Admin-Scope gebracht werden",
    "rule.adminRoleScopes": "Die Scopes der eingebauten Rolle Administrator können nicht geändert werden",
    "rule.builtInRole": "Die eingebaute Rolle '{0}' kann nicht gelöscht werden",
    "rule.roleInUse": "Rolle '{0}' ist noch {1} Benutzern zugeordnet",
    "rule.noAdminLeft": "Ohne den Admin-Scope der Rolle '{0}' bliebe kein Administrator übrig",
    // ── auth ──────────────────────────────────────────────────────────────────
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
  assert(renderMessage("fr", "error.notFound", ["@term.instance", "c1"]) == "Service instance 'c1' not found");
  assert(renderMessage("de", "error.notFound", ["@term.backup", "b1"]) == "Sicherung 'b1' wurde nicht gefunden");
  assert(renderMessage("de", "rule.transition", ["@term.instance", "c1", "stopped", "updating"])
      == "Service-Instanz 'c1' kann nicht von 'stopped' nach 'updating' wechseln");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
