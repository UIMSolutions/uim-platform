/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.project" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.automation_pilot.domain.exceptions.messages;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    // ── term ────────────────────────────────────────────────────────────────────
    "term.project": "Project",
    "term.template": "Template",
    "term.devSpace": "Dev space",
    "term.pipeline": "Pipeline",
    "term.job": "Build job",
    "term.deployment": "Deployment",
    "term.binding": "Service binding",
    "term.generation": "Generation",
    "term.tenant": "Tenant",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── field ───────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.adminPassword": "Administrator password",
    "field.adminUser": "Administrator",
    "field.autoStop": "Auto-stop",
    "field.bindingId": "Service binding",
    "field.branch": "Branch",
    "field.commitId": "Commit",
    "field.contactEmail": "Contact e-mail",
    "field.date": "Date",
    "field.decision": "Decision",
    "field.deploymentId": "Deployment",
    "field.description": "Description",
    "field.details": "Details",
    "field.devSpaceId": "Dev space",
    "field.displayName": "Display name",
    "field.email": "E-mail",
    "field.eventType": "Event",
    "field.extensions": "Extensions",
    "field.generationId": "Generation",
    "field.generationType": "Generation type",
    "field.instanceName": "Instance",
    "field.intervalHours": "Interval (hours)",
    "field.jobId": "Build job",
    "field.kind": "Kind",
    "field.labels": "Labels",
    "field.landscape": "Landscape",
    "field.language": "Language",
    "field.maxDevSpaces": "Max. dev spaces",
    "field.maxGenerationsPerDay": "Max. generations per day",
    "field.maxProjects": "Max. projects",
    "field.message": "Message",
    "field.name": "Name",
    "field.note": "Note",
    "field.outcome": "Outcome",
    "field.owner": "Owner",
    "field.password": "Password",
    "field.pipelineId": "Pipeline",
    "field.plan": "Plan",
    "field.platform": "Platform",
    "field.projectId": "Project",
    "field.projectType": "Project type",
    "field.prompt": "Prompt",
    "field.query": "Search term",
    "field.repository": "Repository",
    "field.roleId": "Role",
    "field.scopes": "Scopes",
    "field.service": "Service",
    "field.services": "Services",
    "field.size": "Size",
    "field.stages": "Stages",
    "field.status": "Status",
    "field.subject": "Subject",
    "field.techStack": "Tech stack",
    "field.templateId": "Template",
    "field.tenant": "Tenant",
    "field.trigger": "Trigger",
    "field.userId": "User",
    "field.userName": "User name",
    "field.value": "Value",
    "field.version": "Version",
    // ── error ───────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' not found",
    "error.exists": "{0} '{1}' already exists",
    "error.required": "{0} is required",
    "error.tooLong": "{0} must not be longer than {1} characters",
    "error.range": "{0} must be between {1} and {2}",
    "error.invalidId": "{0} '{1}' is invalid (1-64 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidValue": "Invalid value for {0}: '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or timestamp",
    "error.invalidVersion": "{0} '{1}' is no semantic version (e.g. 1.4.0, 2.0.0-rc.1)",
    "error.invalidBranch": "'{0}' is no branch name (letters, digits and . _ - /)",
    "error.invalidCommit": "'{0}' is no commit id (7-40 hexadecimal characters)",
    "error.invalidUrl": "'{0}' is no repository URL (https://, http://, ssh:// or git@)",
    "error.stagesRequired": "A pipeline needs at least one stage (build, test, deploy)",
    "error.tooManyLabels": "At most {0} labels are allowed",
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
    // ── rule ────────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} with the name '{1}' already exists",
    "rule.instanceExists": "Project '{0}' already has a binding '{1}'",
    "rule.projectArchived": "Project '{0}' is archived",
    "rule.templateDeprecated": "Template '{0}' is deprecated: choose another one",
    "rule.templateInUse": "Template '{0}' is used by {1} projects: deprecate it instead",
    "rule.pipelineInactive": "Pipeline '{0}' is inactive",
    "rule.pipelineRunning": "Pipeline '{0}' has a running job: wait for it or cancel it",
    "rule.jobNotRunning": "Build job '{0}' is {1} and cannot be changed",
    "rule.jobNotSucceeded": "Only successful builds are deployed ('{0}' is {1})",
    "rule.jobsRemain": "Pipeline '{0}' has a running job",
    "rule.deploymentDecided": "Deployment '{0}' is {1} and cannot be {2}",
    "rule.selfApproval": "Someone else than the requester approves a production deployment (four eyes)",
    "rule.productionRelease": "Production deployments need the Release scope or a decision",
    "rule.noPrevious": "Deployment '{0}' has no previous version to roll back to",
    "rule.devSpaceOwner": "Only the owner '{0}' or an administrator changes this dev space",
    "rule.devSpaceState": "Dev space '{0}' is already {1}",
    "rule.runningDevSpaces": "At most {0} dev spaces of a user run at the same time",
    "rule.devSpaceRunning": "Stop dev space '{0}' first",
    "rule.generationDecided": "Generation '{0}' is {1}",
    "rule.quotaProjects": "The plan of tenant '{0}' allows {1} projects",
    "rule.quotaDevSpaces": "The plan of tenant '{0}' allows {1} dev spaces",
    "rule.quotaGenerations": "The plan of tenant '{0}' allows {1} Joule generations per day",
    "rule.providerOnly": "Tenants are managed in the provider tenant '{0}'",
    "rule.providerTenant": "The provider tenant '{0}' cannot be registered, suspended or offboarded",
    "rule.tenantSuspended": "Tenant '{0}' is suspended",
    "rule.tenantHasUsers": "Tenant '{0}' already has users",
    "rule.seedNotEmpty": "Tenant '{0}' already has projects: demo content needs an empty tenant",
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
    "notification.failedJob": "Build #{0} of {1} failed",
    "notification.failedJobText": "Stage {0} failed: {1}",
    "notification.longJob": "Build #{0} of {1} runs for {2} minutes",
    "notification.longJobText": "Stage {0}; jobs are stopped after {1} minutes.",
    "notification.pendingDeployment": "{0} {1} awaits the production release",
    "notification.pendingDeploymentText": "Requested by {0} for {1}: {2}",
    "notification.devSpaceRunning": "Your dev space '{0}' is running",
    "notification.devSpaceRunningText": "Running since {0}; it stops automatically after {1} hours.",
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
    "change.project.created": "Project created",
    "change.project.updated": "Project changed",
    "change.project.deleted": "Project deleted",
    "change.pipeline.created": "Pipeline created",
    "change.pipeline.updated": "Pipeline changed",
    "change.pipeline.deleted": "Pipeline deleted",
    "change.binding.created": "Service bound",
    "change.binding.deleted": "Service unbound",
    "change.job.started": "Build started",
    "change.job.succeeded": "Build succeeded",
    "change.job.failed": "Build failed",
    "change.job.cancelled": "Build cancelled",
    "change.deployment.created": "Deployment requested",
    "change.deployment.approved": "Release approved",
    "change.deployment.rejected": "Release rejected",
    "change.deployment.rolledBack": "Deployment rolled back",
    "change.generation.created": "Joule generation",
    "change.generation.applied": "Generation applied",
    // ── misc ────────────────────────────────────────────────────────────────────
    "decision.approve": "approved",
    "decision.reject": "rejected",
    "decision.rollback": "rolled back",
    "decision.apply": "applied",
    "decision.discard": "discarded",
    "decision.change": "changed",
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.projects": "projects",
    "quota.devSpaces": "dev spaces",
    "quota.generations": "Joule generations today",
  ];

  german = [
    // ── term ────────────────────────────────────────────────────────────────────
    "term.project": "Projekt",
    "term.template": "Vorlage",
    "term.devSpace": "Entwicklungsbereich",
    "term.pipeline": "Pipeline",
    "term.job": "Build-Job",
    "term.deployment": "Deployment",
    "term.binding": "Service-Bindung",
    "term.generation": "Generierung",
    "term.tenant": "Mandant",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    // ── field ───────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.adminPassword": "Administrator-Kennwort",
    "field.adminUser": "Administrator",
    "field.autoStop": "Automatisch stoppen",
    "field.bindingId": "Service-Bindung",
    "field.branch": "Branch",
    "field.commitId": "Commit",
    "field.contactEmail": "Kontakt-E-Mail",
    "field.date": "Datum",
    "field.decision": "Entscheidung",
    "field.deploymentId": "Deployment",
    "field.description": "Beschreibung",
    "field.details": "Details",
    "field.devSpaceId": "Entwicklungsbereich",
    "field.displayName": "Anzeigename",
    "field.email": "E-Mail",
    "field.eventType": "Ereignis",
    "field.extensions": "Erweiterungen",
    "field.generationId": "Generierung",
    "field.generationType": "Generierungsart",
    "field.instanceName": "Instanz",
    "field.intervalHours": "Intervall (Stunden)",
    "field.jobId": "Build-Job",
    "field.kind": "Art",
    "field.labels": "Labels",
    "field.landscape": "Landschaft",
    "field.language": "Sprache",
    "field.maxDevSpaces": "Max. Entwicklungsbereiche",
    "field.maxGenerationsPerDay": "Max. Generierungen pro Tag",
    "field.maxProjects": "Max. Projekte",
    "field.message": "Meldung",
    "field.name": "Name",
    "field.note": "Notiz",
    "field.outcome": "Ergebnis",
    "field.owner": "Verantwortlich",
    "field.password": "Kennwort",
    "field.pipelineId": "Pipeline",
    "field.plan": "Plan",
    "field.platform": "Plattform",
    "field.projectId": "Projekt",
    "field.projectType": "Projektart",
    "field.prompt": "Prompt",
    "field.query": "Suchbegriff",
    "field.repository": "Repository",
    "field.roleId": "Rolle",
    "field.scopes": "Scopes",
    "field.service": "Service",
    "field.services": "Services",
    "field.size": "Größe",
    "field.stages": "Stufen",
    "field.status": "Status",
    "field.subject": "Betreff",
    "field.techStack": "Technologie",
    "field.templateId": "Vorlage",
    "field.tenant": "Mandant",
    "field.trigger": "Auslöser",
    "field.userId": "Benutzer",
    "field.userName": "Benutzername",
    "field.value": "Wert",
    "field.version": "Version",
    // ── error ───────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' wurde nicht gefunden",
    "error.exists": "{0} '{1}' existiert bereits",
    "error.required": "{0} ist erforderlich",
    "error.tooLong": "{0} darf höchstens {1} Zeichen lang sein",
    "error.range": "{0} muss zwischen {1} und {2} liegen",
    "error.invalidId": "{0} '{1}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
    "error.invalidVersion": "{0} '{1}' ist keine semantische Version (z. B. 1.4.0, 2.0.0-rc.1)",
    "error.invalidBranch": "'{0}' ist kein Branch-Name (Buchstaben, Ziffern und . _ - /)",
    "error.invalidCommit": "'{0}' ist keine Commit-ID (7-40 Hexadezimalzeichen)",
    "error.invalidUrl": "'{0}' ist keine Repository-URL (https://, http://, ssh:// oder git@)",
    "error.stagesRequired": "Eine Pipeline benötigt mindestens eine Stufe (build, test, deploy)",
    "error.tooManyLabels": "Höchstens {0} Labels sind erlaubt",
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
    // ── rule ────────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} mit dem Namen '{1}' existiert bereits",
    "rule.instanceExists": "Projekt '{0}' hat bereits eine Bindung '{1}'",
    "rule.projectArchived": "Projekt '{0}' ist archiviert",
    "rule.templateDeprecated": "Vorlage '{0}' ist veraltet: wählen Sie eine andere",
    "rule.templateInUse": "Vorlage '{0}' wird von {1} Projekten verwendet: markieren Sie sie stattdessen als veraltet",
    "rule.pipelineInactive": "Pipeline '{0}' ist inaktiv",
    "rule.pipelineRunning": "Pipeline '{0}' hat einen laufenden Job: warten Sie oder brechen Sie ihn ab",
    "rule.jobNotRunning": "Build-Job '{0}' ist {1} und kann nicht geändert werden",
    "rule.jobNotSucceeded": "Nur erfolgreiche Builds werden ausgeliefert ('{0}' ist {1})",
    "rule.jobsRemain": "Pipeline '{0}' hat einen laufenden Job",
    "rule.deploymentDecided": "Deployment '{0}' ist {1} und kann nicht {2} werden",
    "rule.selfApproval": "Ein Produktiv-Deployment genehmigt jemand anderes als der Antragsteller (Vier-Augen-Prinzip)",
    "rule.productionRelease": "Produktiv-Deployments benötigen den Release-Scope oder eine Entscheidung",
    "rule.noPrevious": "Deployment '{0}' hat keine vorherige Version für einen Rollback",
    "rule.devSpaceOwner": "Nur der Besitzer '{0}' oder ein Administrator ändert diesen Entwicklungsbereich",
    "rule.devSpaceState": "Entwicklungsbereich '{0}' ist bereits {1}",
    "rule.runningDevSpaces": "Höchstens {0} Entwicklungsbereiche eines Benutzers laufen gleichzeitig",
    "rule.devSpaceRunning": "Stoppen Sie zuerst den Entwicklungsbereich '{0}'",
    "rule.generationDecided": "Generierung '{0}' ist {1}",
    "rule.quotaProjects": "Der Plan von Mandant '{0}' erlaubt {1} Projekte",
    "rule.quotaDevSpaces": "Der Plan von Mandant '{0}' erlaubt {1} Entwicklungsbereiche",
    "rule.quotaGenerations": "Der Plan von Mandant '{0}' erlaubt {1} Joule-Generierungen pro Tag",
    "rule.providerOnly": "Mandanten werden im Provider-Mandanten '{0}' verwaltet",
    "rule.providerTenant": "Der Provider-Mandant '{0}' kann nicht registriert, gesperrt oder entfernt werden",
    "rule.tenantSuspended": "Mandant '{0}' ist gesperrt",
    "rule.tenantHasUsers": "Mandant '{0}' hat bereits Benutzer",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Projekte: Demo-Inhalte benötigen einen leeren Mandanten",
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
    "notification.failedJob": "Build #{0} von {1} ist fehlgeschlagen",
    "notification.failedJobText": "Stufe {0} fehlgeschlagen: {1}",
    "notification.longJob": "Build #{0} von {1} läuft seit {2} Minuten",
    "notification.longJobText": "Stufe {0}; Jobs werden nach {1} Minuten abgebrochen.",
    "notification.pendingDeployment": "{0} {1} wartet auf die Produktivfreigabe",
    "notification.pendingDeploymentText": "Angefordert von {0} für {1}: {2}",
    "notification.devSpaceRunning": "Ihr Entwicklungsbereich '{0}' läuft",
    "notification.devSpaceRunningText": "Läuft seit {0}; er stoppt automatisch nach {1} Stunden.",
    "notification.quota": "Kontingent für {0} fast ausgeschöpft",
    "notification.quotaText": "{1} von {2} im Plan {0} genutzt.",
    "notification.suspendedTenant": "Mandant '{0}' ist gesperrt",
    "notification.suspendedTenantText": "Seine Benutzer können sich bis zur Reaktivierung nicht anmelden.",
    "notification.change": "{0}: {1}",
    "notification.changeText": "{0} durch {1}",
    "notification.lockedUser": "Benutzer '{0}' ist gesperrt",
    "notification.lockedUserText": "Das Konto ist gesperrt; entsperren Sie es in der Administration.",
    "notification.failedLogins": "{0} fehlgeschlagene Anmeldungen in den letzten 24 Stunden",
    "notification.failedLoginsText": "Prüfen Sie das Audit-Protokoll auf Angriffe oder vergessene Kennwörter.",
    // ── change ──────────────────────────────────────────────────────────────────
    "change.project.created": "Projekt angelegt",
    "change.project.updated": "Projekt geändert",
    "change.project.deleted": "Projekt gelöscht",
    "change.pipeline.created": "Pipeline angelegt",
    "change.pipeline.updated": "Pipeline geändert",
    "change.pipeline.deleted": "Pipeline gelöscht",
    "change.binding.created": "Service gebunden",
    "change.binding.deleted": "Service-Bindung entfernt",
    "change.job.started": "Build gestartet",
    "change.job.succeeded": "Build erfolgreich",
    "change.job.failed": "Build fehlgeschlagen",
    "change.job.cancelled": "Build abgebrochen",
    "change.deployment.created": "Deployment angefordert",
    "change.deployment.approved": "Freigabe erteilt",
    "change.deployment.rejected": "Freigabe abgelehnt",
    "change.deployment.rolledBack": "Deployment zurückgerollt",
    "change.generation.created": "Joule-Generierung",
    "change.generation.applied": "Generierung übernommen",
    // ── misc ────────────────────────────────────────────────────────────────────
    "decision.approve": "genehmigt",
    "decision.reject": "abgelehnt",
    "decision.rollback": "zurückgerollt",
    "decision.apply": "übernommen",
    "decision.discard": "verworfen",
    "decision.change": "geändert",
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.projects": "Projekte",
    "quota.devSpaces": "Entwicklungsbereiche",
    "quota.generations": "Joule-Generierungen heute",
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
  assert(renderMessage("fr", "error.notFound", ["@term.project", "p1"]) == "Project 'p1' not found");
  assert(renderMessage("de", "error.notFound", ["@term.devSpace", "d1"]) == "Entwicklungsbereich 'd1' wurde nicht gefunden");
  assert(renderMessage("de", "rule.instanceExists", ["shop", "shop-db"]) == "Projekt 'shop' hat bereits eine Bindung 'shop-db'");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
