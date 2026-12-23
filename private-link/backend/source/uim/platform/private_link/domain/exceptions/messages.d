/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.endpoint" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.private_link.domain.exceptions.messages;

import uim.platform.private_link;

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
    // ── connectivity ────────────────────────────────────────────────────────────
    "term.instance": "Service instance",
    "term.endpoint": "Private endpoint",
    "term.binding": "Service binding",
    "field.applicationId": "Application",
    "field.hostname": "Host name",
    "field.iaasProvider": "IaaS provider",
    "field.labels": "Labels",
    "field.maxBindings": "Max. bindings",
    "field.maxInstances": "Max. service instances",
    "field.port": "Port",
    "field.privateIpAddress": "Private IP address",
    "field.providerEndpointId": "Provider endpoint",
    "field.region": "Region",
    "field.requestMessage": "Request message",
    "field.resourceId": "Resource ID",
    "field.serviceInstanceId": "Service instance",
    "field.statusMessage": "Status message",
    "field.subaccountId": "Subaccount",
    "error.invalidIp": "{0} '{1}' is not an IPv4 or IPv6 address",
    "error.publicIp": "'{0}' is a public address: private endpoints use private address ranges",
    "error.invalidHostname": "{0} '{1}' is not a valid host name (e.g. db.privatelink.example.com)",
    "error.invalidRegion": "Region '{0}' is invalid (lowercase letters, digits and '-', e.g. eu-central-1)",
    "error.invalidResourceId": "'{0}' is not a resource ID of {1}",
    "error.invalidJson": "{0} is not valid JSON",
    "error.jsonObject": "{0} must be a JSON object",
    "error.jsonArray": "{0} must be a JSON array",
    "error.jsonDepth": "{0} is nested too deeply (at most {1} levels)",
    "rule.quotaInstances": "The plan of tenant '{0}' allows {1} service instances",
    "rule.quotaBindings": "The plan of tenant '{0}' allows {1} active bindings",
    "rule.seedNotEmpty": "Tenant '{0}' already has service instances: demo content needs an empty tenant",
    "rule.instanceBound": "Service instance '{0}' still has {1} active bindings: revoke them first",
    "rule.instanceSuspended": "Service instance '{0}' is suspended",
    "rule.instanceNotSuspended": "Service instance '{0}' is not suspended",
    "rule.instanceNotReady": "Service instance '{0}' has no ready private endpoint",
    "rule.endpointsPerInstance": "The plan {1} of service instance '{0}' allows one private endpoint",
    "rule.endpointTransition": "Private endpoint '{0}' cannot change from {1} to {2}",
    "rule.endpointAddress": "Private endpoint '{0}' needs a private IP address, a host name and a port",
    "rule.endpointInUse": "Private endpoint '{0}' is used by {1} active bindings",
    "rule.bindingExists": "Application '{0}' is already bound to service instance '{1}'",
    "rule.bindingRevoked": "Binding '{0}' is already revoked",
    "iaasProvider.azure": "Microsoft Azure",
    "iaasProvider.aws": "Amazon Web Services",
    "iaasProvider.gcp": "Google Cloud",
    "endpointStatus.pendingAcceptance": "pending acceptance",
    "endpointStatus.approved": "approved",
    "endpointStatus.rejected": "rejected",
    "endpointStatus.ready": "ready",
    "endpointStatus.disconnected": "disconnected",
    "endpointStatus.failed": "failed",
    "notification.endpointBroken": "Private endpoint '{0}' is {1}",
    "notification.endpointBrokenText": "Service instance '{0}' cannot reach its IaaS service through it. {1}",
    "notification.endpointPending": "{0} private endpoints await acceptance",
    "notification.endpointPendingText": "The owners of the IaaS resources must approve the connection requests.",
    "notification.instanceSuspended": "Service instance '{0}' is suspended",
    "notification.instanceSuspendedText": "Its {0} active bindings cannot reach the service until it is resumed.",
    "quota.instances": "service instances",
    "quota.bindings": "active bindings",
    "change.instance.created": "Service instance created",
    "change.instance.updated": "Service instance changed",
    "change.instance.deleted": "Service instance deleted",
    "change.instance.suspended": "Service instance suspended",
    "change.instance.resumed": "Service instance resumed",
    "change.endpoint.created": "Private endpoint requested",
    "change.endpoint.updated": "Private endpoint changed",
    "change.endpoint.deleted": "Private endpoint deleted",
    "change.endpoint.approved": "Private endpoint approved",
    "change.endpoint.rejected": "Private endpoint rejected",
    "change.endpoint.statusChanged": "Private endpoint state changed",
    "change.binding.created": "Application bound",
    "change.binding.revoked": "Binding revoked",
    "change.binding.deleted": "Binding deleted",
    // ── file storage ────────────────────────────────────────────────────────────
    "term.file": "File",
    "field.fileName": "File name",
    "field.folder": "Folder",
    "field.contentType": "Content type",
    "field.size": "Size",
    "field.file": "File",
    "error.fileName": "File name '{0}' is invalid (no path, no control characters or any of \\ / : * ? \" < > |)",
    "error.folder": "Folder '{0}' is invalid (names separated by '/')",
    "error.contentType": "Content type '{0}' is invalid",
    "error.fileEmpty": "The file is empty",
    "rule.fileTooLarge": "The file has {0} bytes; at most {1} bytes are allowed",
    "rule.quotaFileBytes": "The file storage of tenant '{0}' is limited to {1} bytes",
    "rule.fileOwner": "Only the owner or a user with the Manage scope may change or delete file '{0}'",
    "change.file.uploaded": "File uploaded",
    "change.file.updated": "File changed",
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
    // ── connectivity ────────────────────────────────────────────────────────────
    "term.instance": "Service-Instanz",
    "term.endpoint": "Privater Endpunkt",
    "term.binding": "Service-Bindung",
    "field.applicationId": "Anwendung",
    "field.hostname": "Hostname",
    "field.iaasProvider": "IaaS-Anbieter",
    "field.labels": "Labels",
    "field.maxBindings": "Max. Bindungen",
    "field.maxInstances": "Max. Service-Instanzen",
    "field.port": "Port",
    "field.privateIpAddress": "Private IP-Adresse",
    "field.providerEndpointId": "Anbieter-Endpunkt",
    "field.region": "Region",
    "field.requestMessage": "Anfragetext",
    "field.resourceId": "Ressourcen-ID",
    "field.serviceInstanceId": "Service-Instanz",
    "field.statusMessage": "Statusmeldung",
    "field.subaccountId": "Subaccount",
    "error.invalidIp": "{0} '{1}' ist keine IPv4- oder IPv6-Adresse",
    "error.publicIp": "'{0}' ist eine öffentliche Adresse: Private Endpunkte verwenden private Adressbereiche",
    "error.invalidHostname": "{0} '{1}' ist kein gültiger Hostname (z. B. db.privatelink.example.com)",
    "error.invalidRegion": "Region '{0}' ist ungültig (Kleinbuchstaben, Ziffern und '-', z. B. eu-central-1)",
    "error.invalidResourceId": "'{0}' ist keine Ressourcen-ID von {1}",
    "error.invalidJson": "{0} ist kein gültiges JSON",
    "error.jsonObject": "{0} muss ein JSON-Objekt sein",
    "error.jsonArray": "{0} muss ein JSON-Array sein",
    "error.jsonDepth": "{0} ist zu tief geschachtelt (höchstens {1} Ebenen)",
    "rule.quotaInstances": "Der Plan des Mandanten '{0}' erlaubt {1} Service-Instanzen",
    "rule.quotaBindings": "Der Plan des Mandanten '{0}' erlaubt {1} aktive Bindungen",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Service-Instanzen: Demo-Inhalte benötigen einen leeren Mandanten",
    "rule.instanceBound": "Service-Instanz '{0}' hat noch {1} aktive Bindungen: Widerrufen Sie diese zuerst",
    "rule.instanceSuspended": "Service-Instanz '{0}' ist gesperrt",
    "rule.instanceNotSuspended": "Service-Instanz '{0}' ist nicht gesperrt",
    "rule.instanceNotReady": "Service-Instanz '{0}' hat keinen bereiten privaten Endpunkt",
    "rule.endpointsPerInstance": "Der Plan {1} der Service-Instanz '{0}' erlaubt einen privaten Endpunkt",
    "rule.endpointTransition": "Privater Endpunkt '{0}' kann nicht von {1} zu {2} wechseln",
    "rule.endpointAddress": "Privater Endpunkt '{0}' benötigt eine private IP-Adresse, einen Hostnamen und einen Port",
    "rule.endpointInUse": "Privater Endpunkt '{0}' wird von {1} aktiven Bindungen verwendet",
    "rule.bindingExists": "Anwendung '{0}' ist bereits an die Service-Instanz '{1}' gebunden",
    "rule.bindingRevoked": "Bindung '{0}' ist bereits widerrufen",
    "iaasProvider.azure": "Microsoft Azure",
    "iaasProvider.aws": "Amazon Web Services",
    "iaasProvider.gcp": "Google Cloud",
    "endpointStatus.pendingAcceptance": "wartet auf Annahme",
    "endpointStatus.approved": "genehmigt",
    "endpointStatus.rejected": "abgelehnt",
    "endpointStatus.ready": "bereit",
    "endpointStatus.disconnected": "getrennt",
    "endpointStatus.failed": "fehlgeschlagen",
    "notification.endpointBroken": "Privater Endpunkt '{0}' ist {1}",
    "notification.endpointBrokenText": "Service-Instanz '{0}' erreicht ihren IaaS-Service darüber nicht. {1}",
    "notification.endpointPending": "{0} private Endpunkte warten auf Annahme",
    "notification.endpointPendingText": "Die Eigentümer der IaaS-Ressourcen müssen die Verbindungsanfragen genehmigen.",
    "notification.instanceSuspended": "Service-Instanz '{0}' ist gesperrt",
    "notification.instanceSuspendedText": "Ihre {0} aktiven Bindungen erreichen den Service erst nach der Freigabe.",
    "quota.instances": "Service-Instanzen",
    "quota.bindings": "aktive Bindungen",
    "change.instance.created": "Service-Instanz angelegt",
    "change.instance.updated": "Service-Instanz geändert",
    "change.instance.deleted": "Service-Instanz gelöscht",
    "change.instance.suspended": "Service-Instanz gesperrt",
    "change.instance.resumed": "Service-Instanz freigegeben",
    "change.endpoint.created": "Privater Endpunkt angefordert",
    "change.endpoint.updated": "Privater Endpunkt geändert",
    "change.endpoint.deleted": "Privater Endpunkt gelöscht",
    "change.endpoint.approved": "Privater Endpunkt genehmigt",
    "change.endpoint.rejected": "Privater Endpunkt abgelehnt",
    "change.endpoint.statusChanged": "Status des privaten Endpunkts geändert",
    "change.binding.created": "Anwendung gebunden",
    "change.binding.revoked": "Bindung widerrufen",
    "change.binding.deleted": "Bindung gelöscht",
    // ── Dateiablage ─────────────────────────────────────────────────────────────
    "term.file": "Datei",
    "field.fileName": "Dateiname",
    "field.folder": "Ordner",
    "field.contentType": "Inhaltstyp",
    "field.size": "Größe",
    "field.file": "Datei",
    "error.fileName": "Dateiname '{0}' ist ungültig (kein Pfad, keine Steuerzeichen und keines von \\ / : * ? \" < > |)",
    "error.folder": "Ordner '{0}' ist ungültig (Namen getrennt durch '/')",
    "error.contentType": "Inhaltstyp '{0}' ist ungültig",
    "error.fileEmpty": "Die Datei ist leer",
    "rule.fileTooLarge": "Die Datei hat {0} Bytes; erlaubt sind höchstens {1} Bytes",
    "rule.quotaFileBytes": "Die Dateiablage des Mandanten '{0}' ist auf {1} Bytes begrenzt",
    "rule.fileOwner": "Nur der Eigentümer oder ein Benutzer mit dem Scope Manage darf die Datei '{0}' ändern oder löschen",
    "change.file.uploaded": "Datei hochgeladen",
    "change.file.updated": "Datei geändert",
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
  assert(renderMessage("fr", "error.notFound", ["@term.endpoint", "ZX"]) == "Private endpoint 'ZX' not found");
  assert(renderMessage("de", "error.notFound", ["@term.binding", "j1"]) == "Service-Bindung 'j1' wurde nicht gefunden");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(renderMessage("en", "error.required", ["@home"]) == "@home is required", "only catalog keys are translated");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
