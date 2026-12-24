/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.situation" or "@field.name") and are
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
    // ── automation ──────────────────────────────────────────────────────────────
    "term.template": "Situation template",
    "term.situation": "Situation",
    "term.action": "Action",
    "term.automationRule": "Automation rule",
    "field.situationTemplateId": "Situation template",
    "field.actionId": "Action",
    "field.actionType": "Action type",
    "field.assignedTo": "Processor",
    "field.category": "Category",
    "field.conditionField": "Condition field",
    "field.conditionOperator": "Operator",
    "field.conditionValue": "Condition value",
    "field.contextData": "Context data",
    "field.entityId": "Business object",
    "field.entityType": "Business object type",
    "field.labels": "Labels",
    "field.maxSubscriptions": "Max. active rules",
    "field.maxSolutions": "Max. situation templates",
    "field.parameters": "Parameters",
    "field.priority": "Priority",
    "field.resolutionHours": "Target time (hours)",
    "field.severity": "Severity",
    "field.sourceSystem": "Source system",
    "field.statusMessage": "Status message",
    "field.target": "Target",
    "error.invalidJson": "{0} is not valid JSON",
    "error.jsonObject": "{0} must be a JSON object",
    "error.jsonArray": "{0} must be a JSON array",
    "error.jsonDepth": "{0} is nested too deeply (at most {1} levels)",
    "error.actionUrl": "'{0}' is not an http(s) URL: actions of type {1} need one",
    "rule.quotaTemplates": "The plan of tenant '{0}' allows {1} situation templates",
    "rule.quotaRules": "The plan of tenant '{0}' allows {1} active automation rules",
    "rule.seedNotEmpty": "Tenant '{0}' already has situation templates: demo content needs an empty tenant",
    "rule.templateOpen": "Situation template '{0}' still has {1} open situations: close them first",
    "rule.templateInactive": "Situation template '{0}' is not active",
    "rule.templateActive": "Situation template '{0}' is already active",
    "rule.situationTransition": "Situation '{0}' cannot change from {1} to {2}",
    "rule.situationClosed": "Situation '{0}' is closed: reopen it first",
    "rule.actionInactive": "Action '{0}' is not active",
    "rule.actionInUse": "Action '{0}' is used by {1} automation rules",
    "rule.noRuleMatched": "No active automation rule of template '{0}' matches situation '{1}'",
    "category.financial": "Finance",
    "category.logistics": "Logistics",
    "category.procurement": "Procurement",
    "category.production": "Production",
    "category.sales": "Sales",
    "category.humanResources": "Human resources",
    "category.maintenance": "Maintenance",
    "category.quality": "Quality",
    "category.compliance": "Compliance",
    "category.custom": "Custom",
    "severity.low": "low",
    "severity.medium": "medium",
    "severity.high": "high",
    "severity.critical": "critical",
    "situationStatus.open": "open",
    "situationStatus.inProgress": "in progress",
    "situationStatus.escalated": "escalated",
    "situationStatus.resolved": "resolved",
    "situationStatus.dismissed": "dismissed",
    "actionType.notification": "Notification",
    "actionType.email": "E-mail",
    "actionType.apiCall": "API call",
    "actionType.webhook": "Webhook",
    "actionType.workflowTrigger": "Workflow",
    "actionType.dataUpdate": "Data update",
    "actionType.approval": "Approval",
    "actionType.script": "Script",
    "notification.situationEscalated": "Situation '{0}' is escalated",
    "notification.situationEscalatedText": "{0}. {1}",
    "notification.situationOverdue": "Situation '{0}' is overdue",
    "notification.situationOverdueText": "{0}: the target time has passed.",
    "notification.situationCritical": "{0} critical situations are not assigned",
    "notification.situationCriticalText": "Assign a processor to each of them.",
    "notification.situationAssigned": "{0} situations are assigned to you",
    "notification.situationAssignedText": "Open or in progress.",
    "quota.templates": "situation templates",
    "quota.rules": "active automation rules",
    "change.template.created": "Situation template created",
    "change.template.updated": "Situation template changed",
    "change.template.deleted": "Situation template deleted",
    "change.template.activated": "Situation template activated",
    "change.template.deactivated": "Situation template deactivated",
    "change.situation.created": "Situation reported",
    "change.situation.updated": "Situation changed",
    "change.situation.deleted": "Situation deleted",
    "change.situation.assigned": "Situation assigned",
    "change.situation.statusChanged": "Situation state changed",
    "change.situation.escalated": "Situation escalated",
    "change.situation.resolved": "Situation resolved",
    "change.situation.dismissed": "Situation dismissed",
    "change.situation.reopened": "Situation reopened",
    "change.situation.automated": "Situation resolved automatically",
    "change.action.created": "Action created",
    "change.action.updated": "Action changed",
    "change.action.deleted": "Action deleted",
    "change.automationRule.created": "Automation rule created",
    "change.automationRule.updated": "Automation rule changed",
    "change.automationRule.deleted": "Automation rule deleted",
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
    // ── Automatisierung ─────────────────────────────────────────────────────────
    "term.template": "Situationsvorlage",
    "term.situation": "Situation",
    "term.action": "Aktion",
    "term.automationRule": "Automatisierungsregel",
    "field.situationTemplateId": "Situationsvorlage",
    "field.actionId": "Aktion",
    "field.actionType": "Aktionstyp",
    "field.assignedTo": "Bearbeiter",
    "field.category": "Kategorie",
    "field.conditionField": "Bedingungsfeld",
    "field.conditionOperator": "Operator",
    "field.conditionValue": "Vergleichswert",
    "field.contextData": "Kontextdaten",
    "field.entityId": "Geschäftsobjekt",
    "field.entityType": "Geschäftsobjekttyp",
    "field.labels": "Labels",
    "field.maxSubscriptions": "Max. aktive Regeln",
    "field.maxSolutions": "Max. Situationsvorlagen",
    "field.parameters": "Parameter",
    "field.priority": "Priorität",
    "field.resolutionHours": "Zielzeit (Stunden)",
    "field.severity": "Schweregrad",
    "field.sourceSystem": "Quellsystem",
    "field.statusMessage": "Statusmeldung",
    "field.target": "Ziel",
    "error.invalidJson": "{0} ist kein gültiges JSON",
    "error.jsonObject": "{0} muss ein JSON-Objekt sein",
    "error.jsonArray": "{0} muss ein JSON-Array sein",
    "error.jsonDepth": "{0} ist zu tief geschachtelt (höchstens {1} Ebenen)",
    "error.actionUrl": "'{0}' ist keine http(s)-URL: Aktionen vom Typ {1} benötigen eine",
    "rule.quotaTemplates": "Der Plan des Mandanten '{0}' erlaubt {1} Situationsvorlagen",
    "rule.quotaRules": "Der Plan des Mandanten '{0}' erlaubt {1} aktive Automatisierungsregeln",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Situationsvorlagen: Demo-Inhalte benötigen einen leeren Mandanten",
    "rule.templateOpen": "Situationsvorlage '{0}' hat noch {1} offene Situationen: Schließen Sie diese zuerst",
    "rule.templateInactive": "Situationsvorlage '{0}' ist nicht aktiv",
    "rule.templateActive": "Situationsvorlage '{0}' ist bereits aktiv",
    "rule.situationTransition": "Situation '{0}' kann nicht von {1} zu {2} wechseln",
    "rule.situationClosed": "Situation '{0}' ist abgeschlossen: Öffnen Sie sie zuerst wieder",
    "rule.actionInactive": "Aktion '{0}' ist nicht aktiv",
    "rule.actionInUse": "Aktion '{0}' wird von {1} Automatisierungsregeln verwendet",
    "rule.noRuleMatched": "Keine aktive Automatisierungsregel der Vorlage '{0}' passt zu Situation '{1}'",
    "category.financial": "Finanzen",
    "category.logistics": "Logistik",
    "category.procurement": "Beschaffung",
    "category.production": "Produktion",
    "category.sales": "Vertrieb",
    "category.humanResources": "Personal",
    "category.maintenance": "Instandhaltung",
    "category.quality": "Qualität",
    "category.compliance": "Compliance",
    "category.custom": "Benutzerdefiniert",
    "severity.low": "niedrig",
    "severity.medium": "mittel",
    "severity.high": "hoch",
    "severity.critical": "kritisch",
    "situationStatus.open": "offen",
    "situationStatus.inProgress": "in Bearbeitung",
    "situationStatus.escalated": "eskaliert",
    "situationStatus.resolved": "gelöst",
    "situationStatus.dismissed": "verworfen",
    "actionType.notification": "Benachrichtigung",
    "actionType.email": "E-Mail",
    "actionType.apiCall": "API-Aufruf",
    "actionType.webhook": "Webhook",
    "actionType.workflowTrigger": "Workflow",
    "actionType.dataUpdate": "Datenänderung",
    "actionType.approval": "Genehmigung",
    "actionType.script": "Skript",
    "notification.situationEscalated": "Situation '{0}' ist eskaliert",
    "notification.situationEscalatedText": "{0}. {1}",
    "notification.situationOverdue": "Situation '{0}' ist überfällig",
    "notification.situationOverdueText": "{0}: Die Zielzeit ist überschritten.",
    "notification.situationCritical": "{0} kritische Situationen sind niemandem zugewiesen",
    "notification.situationCriticalText": "Weisen Sie jeder einen Bearbeiter zu.",
    "notification.situationAssigned": "{0} Situationen sind Ihnen zugewiesen",
    "notification.situationAssignedText": "Offen oder in Bearbeitung.",
    "quota.templates": "Situationsvorlagen",
    "quota.rules": "aktive Automatisierungsregeln",
    "change.template.created": "Situationsvorlage angelegt",
    "change.template.updated": "Situationsvorlage geändert",
    "change.template.deleted": "Situationsvorlage gelöscht",
    "change.template.activated": "Situationsvorlage aktiviert",
    "change.template.deactivated": "Situationsvorlage deaktiviert",
    "change.situation.created": "Situation gemeldet",
    "change.situation.updated": "Situation geändert",
    "change.situation.deleted": "Situation gelöscht",
    "change.situation.assigned": "Situation zugewiesen",
    "change.situation.statusChanged": "Status der Situation geändert",
    "change.situation.escalated": "Situation eskaliert",
    "change.situation.resolved": "Situation gelöst",
    "change.situation.dismissed": "Situation verworfen",
    "change.situation.reopened": "Situation wieder geöffnet",
    "change.situation.automated": "Situation automatisch gelöst",
    "change.action.created": "Aktion angelegt",
    "change.action.updated": "Aktion geändert",
    "change.action.deleted": "Aktion gelöscht",
    "change.automationRule.created": "Automatisierungsregel angelegt",
    "change.automationRule.updated": "Automatisierungsregel geändert",
    "change.automationRule.deleted": "Automatisierungsregel gelöscht",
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
  assert(renderMessage("fr", "error.notFound", ["@term.situation", "ZX"]) == "Situation 'ZX' not found");
  assert(renderMessage("de", "error.notFound", ["@term.automationRule", "j1"]) == "Automatisierungsregel 'j1' wurde nicht gefunden");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(renderMessage("en", "error.required", ["@home"]) == "@home is required", "only catalog keys are translated");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
