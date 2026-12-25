/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.solution" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.solution_lifecycle.domain.exceptions.messages;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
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
    "rule.tenantSuspended": "Tenant '{0}' is suspended",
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
    "notification.changeText": "by {0}",
    "notification.lockedUser": "User '{0}' is locked",
    "notification.lockedUserText": "The account is locked; unlock it in the administration.",
    "notification.failedLogins": "{0} failed logins in the last 24 hours",
    "notification.failedLoginsText": "Check the audit log for attacks or forgotten passwords.",
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.users": "users",
    // ── solution lifecycle ────────────────────────────────────────────────────────
    "term.archive": "Archive",
    "term.solution": "Solution",
    "term.operation": "Operation",
    "term.subscription": "Subscription",
    "field.archiveId": "Archive",
    "field.checksum": "Checksum",
    "field.descriptor": "Deployment descriptor",
    "field.extensionDescriptor": "Extension descriptor",
    "field.fileName": "File name",
    "field.fileSizeBytes": "File size",
    "field.maxSolutions": "Max. solutions",
    "field.maxSubscriptions": "Max. subscriptions",
    "field.modules": "Modules",
    "field.mtaId": "MTA ID",
    "field.mtaVersion": "Version",
    "field.namespace": "Namespace",
    "field.providerMtaId": "MTA ID of the provider",
    "field.providerSpaceId": "Space of the provider",
    "field.providerTenantId": "Provider tenant",
    "field.solutionType": "Solution type",
    "field.spaceId": "Space",
    "field.statusMessage": "Status message",
    "field.targetPlatforms": "Target platforms",
    "error.invalidJson": "{0} is not valid JSON",
    "error.jsonObject": "{0} must be a JSON object",
    "error.jsonArray": "{0} must be a JSON array",
    "error.jsonDepth": "{0} is nested too deeply (at most {1} levels)",
    "error.invalidMtaId": "{0} '{1}' is invalid (1-128 letters, digits, '.', '_', '-')",
    "error.invalidVersion": "{0} '{1}' is not a version (e.g. 1.4.0 or 2.0.0-rc.1)",
    "error.fileName": "File name '{0}' is invalid (no path, no control characters)",
    "error.checksum": "Checksum '{0}' is invalid (hexadecimal MD5, SHA-1 or SHA-256)",
    "error.descriptorList": "Deployment descriptor: '{0}' must be a list",
    "error.descriptorName": "Deployment descriptor: every entry of '{0}' needs a name",
    "error.descriptorDuplicate": "Deployment descriptor: module '{0}' is defined twice",
    "error.descriptorUnresolved": "Deployment descriptor: module '{0}' requires '{1}', which nothing provides",
    "error.descriptorMismatch": "{0} '{1}' differs from the deployment descriptor ('{2}')",
    "error.extensionTarget": "The extension descriptor extends '{0}', not '{1}'",
    "rule.archiveExists": "Version {1} of '{0}' is already registered",
    "rule.archiveInUse": "Archive '{0}' is used by {1} solutions or running operations",
    "rule.quotaSolutions": "The plan of tenant '{0}' allows {1} solutions",
    "rule.quotaSubscriptions": "The plan of tenant '{0}' allows {1} subscriptions",
    "rule.seedNotEmpty": "Tenant '{0}' already has archives: demo content needs an empty tenant",
    "rule.solutionExists": "'{0}' is already deployed here: update it instead",
    "rule.solutionBusy": "Another operation on '{0}' is still running",
    "rule.updateOtherMta": "The archive contains '{0}', not '{1}'",
    "rule.solutionSubscribed": "'{0}' cannot be undeployed: {1} tenants are subscribed",
    "rule.tenantProvides": "Tenant '{0}' cannot be offboarded: {1} subscriptions of other tenants use its solutions",
    "rule.notProvided": "Tenant '{1}' does not provide a deployed solution '{0}'",
    "rule.ownSolution": "A tenant cannot subscribe to its own solution",
    "rule.alreadySubscribed": "'{0}' of tenant '{1}' is already subscribed",
    "rule.operationEnded": "Operation '{0}' has already ended",
    "notification.operationFailed": "{0} of '{1}' failed",
    "notification.operationRunning": "{0} of '{1}' is running",
    "notification.operationRunningText": "{0} % - {1}",
    "notification.operationFinished": "{0} of '{1}' finished",
    "notification.operationFinishedText": "Version {0}",
    "notification.updateAvailable": "Update for '{0}' available",
    "notification.updateAvailableText": "Version {1} is registered, {0} is deployed.",
    "operationType.deploy": "Deployment",
    "operationType.update": "Update",
    "operationType.undeploy": "Undeployment",
    "operationType.subscribe": "Subscription",
    "operationType.unsubscribe": "Unsubscription",
    "quota.solutions": "solutions",
    "quota.subscriptions": "subscriptions",
    "change.archive.created": "Archive registered",
    "change.archive.updated": "Archive changed",
    "change.archive.deleted": "Archive deleted",
    "change.solution.deployed": "Solution deployed",
    "change.solution.updated": "Solution updated",
    "change.solution.undeployed": "Solution undeployed",
    "change.subscription.subscribed": "Solution subscribed",
    "change.subscription.unsubscribed": "Subscription ended",
    "change.operation.aborted": "Operation aborted",
    // ── files ───────────────────────────────────────────────────────────────────
    "term.file": "File",
    "field.fileId": "File ID",
    "field.folder": "Folder",
    "error.invalidFolder": "'{0}' is not a valid folder",
    "error.fileEncoding": "The file name, folder and description must be valid UTF-8",
    "error.fileEmpty": "The file is missing or empty",
    "error.fileTooLarge": "The file has {0} bytes; at most {1} bytes are allowed",
    "rule.fileNotOwner": "Only the uploader or a user with the right Manage may delete '{0}'",
    "rule.fileChecksum": "'{0}' is not the file of archive '{1}': the SHA-256 checksums differ",
    "change.file.uploaded": "File uploaded",
    "change.file.deleted": "File deleted",
  ];

  german = [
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
    "rule.tenantSuspended": "Mandant '{0}' ist gesperrt",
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
    "notification.changeText": "von {0}",
    "notification.lockedUser": "Benutzer '{0}' ist gesperrt",
    "notification.lockedUserText": "Das Konto ist gesperrt; entsperren Sie es in der Administration.",
    "notification.failedLogins": "{0} fehlgeschlagene Anmeldungen in den letzten 24 Stunden",
    "notification.failedLoginsText": "Prüfen Sie das Audit-Protokoll auf Angriffe oder vergessene Kennwörter.",
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.users": "Benutzer",
    // ── Lebenszyklus der Lösungen ─────────────────────────────────────────────────
    "term.archive": "Archiv",
    "term.solution": "Lösung",
    "term.operation": "Vorgang",
    "term.subscription": "Abonnement",
    "field.archiveId": "Archiv",
    "field.checksum": "Prüfsumme",
    "field.descriptor": "Deployment-Deskriptor",
    "field.extensionDescriptor": "Erweiterungsdeskriptor",
    "field.fileName": "Dateiname",
    "field.fileSizeBytes": "Dateigröße",
    "field.maxSolutions": "Max. Lösungen",
    "field.maxSubscriptions": "Max. Abonnements",
    "field.modules": "Module",
    "field.mtaId": "MTA-ID",
    "field.mtaVersion": "Version",
    "field.namespace": "Namensraum",
    "field.providerMtaId": "MTA-ID des Anbieters",
    "field.providerSpaceId": "Space des Anbieters",
    "field.providerTenantId": "Anbieter-Mandant",
    "field.solutionType": "Lösungstyp",
    "field.spaceId": "Space",
    "field.statusMessage": "Statusmeldung",
    "field.targetPlatforms": "Zielplattformen",
    "error.invalidJson": "{0} ist kein gültiges JSON",
    "error.jsonObject": "{0} muss ein JSON-Objekt sein",
    "error.jsonArray": "{0} muss ein JSON-Array sein",
    "error.jsonDepth": "{0} ist zu tief geschachtelt (höchstens {1} Ebenen)",
    "error.invalidMtaId": "{0} '{1}' ist ungültig (1-128 Buchstaben, Ziffern, '.', '_', '-')",
    "error.invalidVersion": "{0} '{1}' ist keine Version (z. B. 1.4.0 oder 2.0.0-rc.1)",
    "error.fileName": "Dateiname '{0}' ist ungültig (kein Pfad, keine Steuerzeichen)",
    "error.checksum": "Prüfsumme '{0}' ist ungültig (hexadezimale MD5-, SHA-1- oder SHA-256-Summe)",
    "error.descriptorList": "Deployment-Deskriptor: '{0}' muss eine Liste sein",
    "error.descriptorName": "Deployment-Deskriptor: Jeder Eintrag von '{0}' benötigt einen Namen",
    "error.descriptorDuplicate": "Deployment-Deskriptor: Modul '{0}' ist doppelt definiert",
    "error.descriptorUnresolved": "Deployment-Deskriptor: Modul '{0}' benötigt '{1}', das nirgends bereitgestellt wird",
    "error.descriptorMismatch": "{0} '{1}' weicht vom Deployment-Deskriptor ab ('{2}')",
    "error.extensionTarget": "Der Erweiterungsdeskriptor erweitert '{0}', nicht '{1}'",
    "rule.archiveExists": "Version {1} von '{0}' ist bereits registriert",
    "rule.archiveInUse": "Archiv '{0}' wird von {1} Lösungen oder laufenden Vorgängen verwendet",
    "rule.quotaSolutions": "Der Plan des Mandanten '{0}' erlaubt {1} Lösungen",
    "rule.quotaSubscriptions": "Der Plan des Mandanten '{0}' erlaubt {1} Abonnements",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Archive: Demo-Inhalte benötigen einen leeren Mandanten",
    "rule.solutionExists": "'{0}' ist hier bereits deployt: Aktualisieren Sie die Lösung stattdessen",
    "rule.solutionBusy": "Ein anderer Vorgang für '{0}' läuft noch",
    "rule.updateOtherMta": "Das Archiv enthält '{0}', nicht '{1}'",
    "rule.solutionSubscribed": "'{0}' kann nicht entfernt werden: {1} Mandanten haben die Lösung abonniert",
    "rule.tenantProvides": "Mandant '{0}' kann nicht entfernt werden: {1} Abonnements anderer Mandanten nutzen seine Lösungen",
    "rule.notProvided": "Mandant '{1}' bietet keine bereitgestellte Lösung '{0}' an",
    "rule.ownSolution": "Ein Mandant kann seine eigene Lösung nicht abonnieren",
    "rule.alreadySubscribed": "'{0}' des Mandanten '{1}' ist bereits abonniert",
    "rule.operationEnded": "Vorgang '{0}' ist bereits beendet",
    "notification.operationFailed": "{0} von '{1}' ist fehlgeschlagen",
    "notification.operationRunning": "{0} von '{1}' läuft",
    "notification.operationRunningText": "{0} % - {1}",
    "notification.operationFinished": "{0} von '{1}' ist abgeschlossen",
    "notification.operationFinishedText": "Version {0}",
    "notification.updateAvailable": "Aktualisierung für '{0}' verfügbar",
    "notification.updateAvailableText": "Version {1} ist registriert, {0} ist deployt.",
    "operationType.deploy": "Deployment",
    "operationType.update": "Aktualisierung",
    "operationType.undeploy": "Entfernung",
    "operationType.subscribe": "Abonnement",
    "operationType.unsubscribe": "Kündigung",
    "quota.solutions": "Lösungen",
    "quota.subscriptions": "Abonnements",
    "change.archive.created": "Archiv registriert",
    "change.archive.updated": "Archiv geändert",
    "change.archive.deleted": "Archiv gelöscht",
    "change.solution.deployed": "Lösung deployt",
    "change.solution.updated": "Lösung aktualisiert",
    "change.solution.undeployed": "Lösung entfernt",
    "change.subscription.subscribed": "Lösung abonniert",
    "change.subscription.unsubscribed": "Abonnement beendet",
    "change.operation.aborted": "Vorgang abgebrochen",
    // ── Dateien ─────────────────────────────────────────────────────────────────
    "term.file": "Datei",
    "field.fileId": "Datei-ID",
    "field.folder": "Ordner",
    "error.invalidFolder": "'{0}' ist kein gültiger Ordner",
    "error.fileEncoding": "Dateiname, Ordner und Beschreibung müssen gültiges UTF-8 sein",
    "error.fileEmpty": "Die Datei fehlt oder ist leer",
    "error.fileTooLarge": "Die Datei hat {0} Bytes; erlaubt sind höchstens {1} Bytes",
    "rule.fileNotOwner": "Nur der Hochladende oder ein Benutzer mit dem Recht Manage darf '{0}' löschen",
    "rule.fileChecksum": "'{0}' ist nicht die Datei des Archivs '{1}': Die SHA-256-Prüfsummen unterscheiden sich",
    "change.file.uploaded": "Datei hochgeladen",
    "change.file.deleted": "Datei gelöscht",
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
string renderMessage(string language, string key, const string[] args) @trusted {
  auto text = catalogText(language, key);
  foreach (i, a; args) {
    auto value = a.length > 1 && a[0] == '@' && a[1 .. $] in english ? catalogText(language, a[1 .. $]) : a;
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
  assert(renderMessage("fr", "error.notFound", ["@term.solution", "ZX"]) == "Solution 'ZX' not found");
  assert(renderMessage("de", "error.notFound", ["@term.operation", "j1"]) == "Vorgang 'j1' wurde nicht gefunden");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(renderMessage("en", "error.required", ["@home"]) == "@home is required", "only catalog keys are translated");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
