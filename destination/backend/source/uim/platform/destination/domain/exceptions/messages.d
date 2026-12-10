/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.destination" or "@field.url") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.destination.domain.exceptions.messages;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    // ── term ────────────────────────────────────────────────────────────────────
    "term.destination": "Destination",
    "term.fragment": "Destination fragment",
    "term.certificate": "Certificate",
    "term.tenant": "Tenant",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── field ───────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.adminPassword": "Administrator password",
    "field.adminUser": "Administrator",
    "field.authentication": "Authentication",
    "field.certificateId": "Certificate",
    "field.clientId": "Client ID",
    "field.clientSecret": "Client secret",
    "field.contactEmail": "Contact e-mail",
    "field.content": "Content",
    "field.date": "Date",
    "field.description": "Description",
    "field.destinationId": "Destination",
    "field.destinationType": "Type",
    "field.details": "Details",
    "field.displayName": "Display name",
    "field.email": "E-mail",
    "field.eventType": "Event",
    "field.format": "Format",
    "field.fragment": "Fragment",
    "field.fragmentId": "Fragment",
    "field.fragments": "Fragments",
    "field.issuer": "Issuer",
    "field.keyStoreId": "Keystore",
    "field.kind": "Kind",
    "field.language": "Language",
    "field.level": "Level",
    "field.locationId": "Cloud Connector location",
    "field.maxCertificates": "Max. certificates",
    "field.maxDestinations": "Max. destinations",
    "field.maxFragments": "Max. fragments",
    "field.message": "Message",
    "field.name": "Name",
    "field.password": "Password",
    "field.plan": "Plan",
    "field.properties": "Additional properties",
    "field.proxyType": "Proxy type",
    "field.query": "Search term",
    "field.roleId": "Role",
    "field.scopes": "Scopes",
    "field.serialNumber": "Serial number",
    "field.serviceInstance": "Service instance",
    "field.status": "Status",
    "field.subject": "Subject",
    "field.tenant": "Tenant",
    "field.tokenServicePassword": "Token service password",
    "field.tokenServiceUrl": "Token service URL",
    "field.tokenServiceUser": "Token service user",
    "field.trustStoreId": "Truststore",
    "field.url": "URL",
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
    "error.range": "{0} must be between {1} and {2}",
    "error.invalidId": "{0} '{1}' is invalid (1-64 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidName": "{0} '{1}' is invalid (1-200 characters: letters, digits, '_' and '-'; starting with a letter or digit)",
    "error.invalidValue": "Invalid value for {0}: '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or timestamp",
    "error.invalidUrl": "{0} '{1}' is invalid (allowed: {2})",
    "error.invalidAddress": "'{0}' is no address (host:port)",
    "error.invalidProperty": "'{0}' is no additional property (key=value)",
    "error.invalidPropertyKey": "'{0}' is no property key (letters, digits, '.', '_', '-'; starting with a letter)",
    "error.reservedProperty": "'{0}' is an attribute of the destination, not an additional property",
    "error.authenticationType": "Authentication {0} is not supported for destinations of type {1}",
    "error.authenticationNeeds": "Authentication {0} needs {1}",
    "error.needsOnPremise": "Authentication {0} needs the proxy type OnPremise",
    "error.instanceWithoutLevel": "A service instance is only set for destinations of the level serviceInstance",
    "error.invalidCertificate": "The certificate cannot be read: {0}",
    "error.invalidFileName": "'{0}' is no file name",
    "error.validityOrder": "The end of the validity is before its start",
    "error.certificateKind": "Certificate '{0}' is a {1}, a {2} is required",
    "error.importContent": "The import content is no JSON array of destinations: {0}",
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
    "rule.destinationNameExists": "A destination '{0}' already exists on this level{1}",
    "rule.destinationInactive": "Destination '{0}' is inactive",
    "rule.noDestination": "No active destination '{0}' found{1}",
    "rule.fragmentInUse": "Fragment '{0}' is used by {1} destinations",
    "rule.certificateInUse": "Certificate '{0}' is used by {1} destinations or fragments",
    "rule.quotaDestinations": "The plan of tenant '{0}' allows {1} destinations",
    "rule.quotaCertificates": "The plan of tenant '{0}' allows {1} certificates",
    "rule.quotaFragments": "The plan of tenant '{0}' allows {1} fragments",
    "rule.providerOnly": "Tenants are managed in the provider tenant '{0}'",
    "rule.providerTenant": "The provider tenant '{0}' cannot be registered, suspended or offboarded",
    "rule.tenantSuspended": "Tenant '{0}' is suspended",
    "rule.tenantHasUsers": "Tenant '{0}' already has users",
    "rule.seedNotEmpty": "Tenant '{0}' already has destinations: demo content needs an empty tenant",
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
    // ── connection check ────────────────────────────────────────────────────────
    "check.ok": "Reachable: HTTP {0} in {1} ms",
    "check.refused": "Reachable, but HTTP {0}: check the credentials or the path",
    "check.serverError": "The remote system answered HTTP {0}",
    "check.unreachable": "Not reachable: {0}",
    "check.incomplete": "The configuration is incomplete: {0}",
    "check.onPremise": "Configuration complete; on-premise systems are reached through the Cloud Connector location '{0}' and cannot be checked from here",
    "check.notHttp": "Configuration complete; {0} destinations cannot be checked from here",
    "check.offline": "Configuration complete; outbound connections are switched off (allowOutbound)",
    "check.token": "Token service: {0}",
    "check.tokenOk": "token received",
    // ── auth tokens of a lookup ─────────────────────────────────────────────────
    "token.userTokenRequired": "Authentication {0} needs the user token of the caller (X-user-token)",
    "token.unsupported": "Authentication {0} is not supported by the token service of this destination service",
    "token.failed": "The token service answered HTTP {0}: {1}",
    "token.unreachable": "The token service is not reachable: {0}",
    "token.invalid": "The token service answered without access_token",
    "token.offline": "Outbound connections are switched off (allowOutbound): no token was requested",
    // ── notification ────────────────────────────────────────────────────────────
    "notification.certificateExpired": "Certificate '{0}' has expired",
    "notification.certificateExpiredText": "Expired on {0}; {1} destinations or fragments use it.",
    "notification.certificateExpiring": "Certificate '{0}' expires in {1} days",
    "notification.certificateExpiringText": "Valid to {0}; {1} destinations or fragments use it. Upload the renewed certificate.",
    "notification.failedCheck": "Connection check of '{0}' failed",
    "notification.failedCheckText": "{0}",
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
    "change.destination.created": "Destination created",
    "change.destination.updated": "Destination changed",
    "change.destination.deleted": "Destination deleted",
    "change.fragment.created": "Fragment created",
    "change.fragment.updated": "Fragment changed",
    "change.fragment.deleted": "Fragment deleted",
    "change.certificate.created": "Certificate uploaded",
    "change.certificate.updated": "Certificate changed",
    "change.certificate.deleted": "Certificate deleted",
    "change.import.done": "Destinations imported",
    // ── misc ────────────────────────────────────────────────────────────────────
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.destinations": "destinations",
    "quota.certificates": "certificates",
    "quota.fragments": "fragments",
  ];

  german = [
    // ── term ────────────────────────────────────────────────────────────────────
    "term.destination": "Destination",
    "term.fragment": "Destination-Fragment",
    "term.certificate": "Zertifikat",
    "term.tenant": "Mandant",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    // ── field ───────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.adminPassword": "Administrator-Kennwort",
    "field.adminUser": "Administrator",
    "field.authentication": "Authentifizierung",
    "field.certificateId": "Zertifikat",
    "field.clientId": "Client-ID",
    "field.clientSecret": "Client-Secret",
    "field.contactEmail": "Kontakt-E-Mail",
    "field.content": "Inhalt",
    "field.date": "Datum",
    "field.description": "Beschreibung",
    "field.destinationId": "Destination",
    "field.destinationType": "Typ",
    "field.details": "Details",
    "field.displayName": "Anzeigename",
    "field.email": "E-Mail",
    "field.eventType": "Ereignis",
    "field.format": "Format",
    "field.fragment": "Fragment",
    "field.fragmentId": "Fragment",
    "field.fragments": "Fragmente",
    "field.issuer": "Aussteller",
    "field.keyStoreId": "Keystore",
    "field.kind": "Art",
    "field.language": "Sprache",
    "field.level": "Ebene",
    "field.locationId": "Cloud-Connector-Standort",
    "field.maxCertificates": "Max. Zertifikate",
    "field.maxDestinations": "Max. Destinations",
    "field.maxFragments": "Max. Fragmente",
    "field.message": "Nachricht",
    "field.name": "Name",
    "field.password": "Kennwort",
    "field.plan": "Plan",
    "field.properties": "Zusätzliche Eigenschaften",
    "field.proxyType": "Proxy-Typ",
    "field.query": "Suchbegriff",
    "field.roleId": "Rolle",
    "field.scopes": "Scopes",
    "field.serialNumber": "Seriennummer",
    "field.serviceInstance": "Service-Instanz",
    "field.status": "Status",
    "field.subject": "Inhaber",
    "field.tenant": "Mandant",
    "field.tokenServicePassword": "Kennwort des Token-Service",
    "field.tokenServiceUrl": "URL des Token-Service",
    "field.tokenServiceUser": "Benutzer des Token-Service",
    "field.trustStoreId": "Truststore",
    "field.url": "URL",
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
    "error.range": "{0} muss zwischen {1} und {2} liegen",
    "error.invalidId": "{0} '{1}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidName": "{0} '{1}' ist ungültig (1-200 Zeichen: Buchstaben, Ziffern, '_' und '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
    "error.invalidUrl": "{0} '{1}' ist ungültig (erlaubt: {2})",
    "error.invalidAddress": "'{0}' ist keine Adresse (Host:Port)",
    "error.invalidProperty": "'{0}' ist keine zusätzliche Eigenschaft (Schlüssel=Wert)",
    "error.invalidPropertyKey": "'{0}' ist kein Eigenschaftsschlüssel (Buchstaben, Ziffern, '.', '_', '-'; beginnend mit einem Buchstaben)",
    "error.reservedProperty": "'{0}' ist ein Attribut der Destination, keine zusätzliche Eigenschaft",
    "error.authenticationType": "Die Authentifizierung {0} wird für Destinations vom Typ {1} nicht unterstützt",
    "error.authenticationNeeds": "Die Authentifizierung {0} benötigt {1}",
    "error.needsOnPremise": "Die Authentifizierung {0} benötigt den Proxy-Typ OnPremise",
    "error.instanceWithoutLevel": "Eine Service-Instanz wird nur bei Destinations der Ebene serviceInstance angegeben",
    "error.invalidCertificate": "Das Zertifikat kann nicht gelesen werden: {0}",
    "error.invalidFileName": "'{0}' ist kein Dateiname",
    "error.validityOrder": "Das Ende der Gültigkeit liegt vor ihrem Beginn",
    "error.certificateKind": "Zertifikat '{0}' ist ein {1}, benötigt wird ein {2}",
    "error.importContent": "Der Importinhalt ist kein JSON-Array von Destinations: {0}",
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
    "rule.destinationNameExists": "Eine Destination '{0}' existiert auf dieser Ebene bereits{1}",
    "rule.destinationInactive": "Destination '{0}' ist inaktiv",
    "rule.noDestination": "Keine aktive Destination '{0}' gefunden{1}",
    "rule.fragmentInUse": "Fragment '{0}' wird von {1} Destinations verwendet",
    "rule.certificateInUse": "Zertifikat '{0}' wird von {1} Destinations oder Fragmenten verwendet",
    "rule.quotaDestinations": "Der Plan des Mandanten '{0}' erlaubt {1} Destinations",
    "rule.quotaCertificates": "Der Plan des Mandanten '{0}' erlaubt {1} Zertifikate",
    "rule.quotaFragments": "Der Plan des Mandanten '{0}' erlaubt {1} Fragmente",
    "rule.providerOnly": "Mandanten werden im Provider-Mandanten '{0}' verwaltet",
    "rule.providerTenant": "Der Provider-Mandant '{0}' kann nicht registriert, gesperrt oder entfernt werden",
    "rule.tenantSuspended": "Mandant '{0}' ist gesperrt",
    "rule.tenantHasUsers": "Mandant '{0}' hat bereits Benutzer",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Destinations: Demo-Inhalte benötigen einen leeren Mandanten",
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
    // ── connection check ────────────────────────────────────────────────────────
    "check.ok": "Erreichbar: HTTP {0} in {1} ms",
    "check.refused": "Erreichbar, aber HTTP {0}: Anmeldedaten oder Pfad prüfen",
    "check.serverError": "Das entfernte System antwortete mit HTTP {0}",
    "check.unreachable": "Nicht erreichbar: {0}",
    "check.incomplete": "Die Konfiguration ist unvollständig: {0}",
    "check.onPremise": "Konfiguration vollständig; On-Premise-Systeme werden über den Cloud-Connector-Standort '{0}' erreicht und können von hier nicht geprüft werden",
    "check.notHttp": "Konfiguration vollständig; {0}-Destinations können von hier nicht geprüft werden",
    "check.offline": "Konfiguration vollständig; ausgehende Verbindungen sind ausgeschaltet (allowOutbound)",
    "check.token": "Token-Service: {0}",
    "check.tokenOk": "Token erhalten",
    // ── auth tokens of a lookup ─────────────────────────────────────────────────
    "token.userTokenRequired": "Die Authentifizierung {0} benötigt das Benutzer-Token des Aufrufers (X-user-token)",
    "token.unsupported": "Die Authentifizierung {0} wird vom Token-Service dieses Destination-Service nicht unterstützt",
    "token.failed": "Der Token-Service antwortete mit HTTP {0}: {1}",
    "token.unreachable": "Der Token-Service ist nicht erreichbar: {0}",
    "token.invalid": "Der Token-Service antwortete ohne access_token",
    "token.offline": "Ausgehende Verbindungen sind ausgeschaltet (allowOutbound): es wurde kein Token angefordert",
    // ── notification ────────────────────────────────────────────────────────────
    "notification.certificateExpired": "Zertifikat '{0}' ist abgelaufen",
    "notification.certificateExpiredText": "Abgelaufen am {0}; {1} Destinations oder Fragmente verwenden es.",
    "notification.certificateExpiring": "Zertifikat '{0}' läuft in {1} Tagen ab",
    "notification.certificateExpiringText": "Gültig bis {0}; {1} Destinations oder Fragmente verwenden es. Laden Sie das erneuerte Zertifikat hoch.",
    "notification.failedCheck": "Verbindungstest von '{0}' fehlgeschlagen",
    "notification.failedCheckText": "{0}",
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
    "change.destination.created": "Destination angelegt",
    "change.destination.updated": "Destination geändert",
    "change.destination.deleted": "Destination gelöscht",
    "change.fragment.created": "Fragment angelegt",
    "change.fragment.updated": "Fragment geändert",
    "change.fragment.deleted": "Fragment gelöscht",
    "change.certificate.created": "Zertifikat hochgeladen",
    "change.certificate.updated": "Zertifikat geändert",
    "change.certificate.deleted": "Zertifikat gelöscht",
    "change.import.done": "Destinations importiert",
    // ── misc ────────────────────────────────────────────────────────────────────
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.destinations": "Destinations",
    "quota.certificates": "Zertifikate",
    "quota.fragments": "Fragmente",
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
/// connection check), rendered later in the reader's language.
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
  assert(renderMessage("fr", "error.notFound", ["@term.destination", "erp"]) == "Destination 'erp' not found");
  assert(renderMessage("de", "error.notFound", ["@term.certificate", "c1"]) == "Zertifikat 'c1' wurde nicht gefunden");
  assert(renderMessage("de", "error.authenticationNeeds", ["BasicAuthentication", "@field.password"]) == "Die Authentifizierung BasicAuthentication benötigt Kennwort");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  auto stored = encodeMessage("check.ok", "200", "35");
  assert(decodeMessage("en", stored) == "Reachable: HTTP 200 in 35 ms" && decodeMessage("de", stored) == "Erreichbar: HTTP 200 in 35 ms");
  assert(decodeMessage("de", "plain text") == "plain text" && decodeMessage("en", "") == "");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
