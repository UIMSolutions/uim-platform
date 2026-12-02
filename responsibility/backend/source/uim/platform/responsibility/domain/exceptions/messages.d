/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.cluster" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.responsibility.domain.exceptions.messages;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    // ── terms (resources) ──────────────────────────────────────────────────
    "term.workspace": "Workspace",
    "term.cluster": "Cluster",
    "term.warehouse": "SQL warehouse",
    "term.notebook": "Notebook",
    "term.job": "Job",
    "term.run": "Job run",
    "term.table": "Table",
    "term.dataProduct": "Data product",
    "term.experiment": "Experiment",
    "term.model": "Model",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── fields ─────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.artifactLocation": "Artifact location",
    "field.autoStopMinutes": "Auto stop (minutes)",
    "field.autoTerminationMinutes": "Auto termination (minutes)",
    "field.autoscaleMaxWorkers": "Maximum workers",
    "field.autoscaleMinWorkers": "Minimum workers",
    "field.catalogName": "Catalog",
    "field.cloudProvider": "Cloud provider",
    "field.clusterId": "Cluster",
    "field.clusterType": "Cluster type",
    "field.columns": "Columns",
    "field.comment": "Comment",
    "field.content": "Source",
    "field.credentialId": "Credential",
    "field.date": "Date",
    "field.description": "Description",
    "field.details": "Details",
    "field.displayName": "Display name",
    "field.driverNodeType": "Driver node type",
    "field.email": "E-mail",
    "field.emailOnFailure": "E-mail on failure",
    "field.entryPoint": "Entry point",
    "field.eventType": "Event type",
    "field.experimentId": "Experiment",
    "field.format": "Format",
    "field.jobId": "Job",
    "field.language": "Language",
    "field.lifecycleStage": "Lifecycle stage",
    "field.maxClusters": "Maximum clusters",
    "field.maxConcurrentRuns": "Maximum concurrent runs",
    "field.maxRetries": "Maximum retries",
    "field.message": "Message",
    "field.minClusters": "Minimum clusters",
    "field.name": "Name",
    "field.nodeType": "Worker node type",
    "field.notebookPath": "Notebook path",
    "field.numWorkers": "Workers",
    "field.parameters": "Parameters",
    "field.password": "Password",
    "field.path": "Path",
    "field.provider": "Provider",
    "field.region": "Region",
    "field.retryIntervalSeconds": "Retry interval (seconds)",
    "field.roleId": "Role",
    "field.schedule": "Schedule",
    "field.schemaName": "Schema",
    "field.shareMode": "Share mode",
    "field.size": "Size",
    "field.source": "Source",
    "field.sourceSystem": "Source system",
    "field.sparkVersion": "Spark version",
    "field.stage": "Stage",
    "field.state": "State",
    "field.stateMessage": "State message",
    "field.status": "Status",
    "field.storageLocation": "Storage location",
    "field.storageRoot": "Storage root",
    "field.subject": "Subject",
    "field.tableName": "Table",
    "field.tableType": "Table type",
    "field.tags": "Tags",
    "field.targetCatalog": "Target catalog",
    "field.targetSchema": "Target schema",
    "field.taskType": "Task type",
    "field.tenant": "Tenant",
    "field.tier": "Tier",
    "field.timeoutSeconds": "Timeout (seconds)",
    "field.timezone": "Time zone",
    "field.url": "URL",
    "field.userName": "User name",
    "field.value": "Value",
    "field.version": "Version",
    "field.viewDefinition": "View definition",
    "field.warehouseId": "SQL warehouse",
    "field.warehouseType": "Warehouse type",
    "field.workspaceId": "Workspace",
    // ── input errors ───────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' not found",
    "error.exists": "{0} '{1}' already exists",
    "error.required": "{0} is required",
    "error.tooLong": "{0} must not exceed {1} characters",
    "error.range": "{0} must be between {1} and {2}",
    "error.invalidId": "{0} '{1}' is invalid (1-64 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidValue": "Invalid {0} '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or date-time",
    "error.invalidIdentifier": "{0} '{1}' is not a valid name (a letter or '_', then letters, digits or '_')",
    "error.invalidPath": "{0} '{1}' is not a valid workspace path (absolute, e.g. /Repos/etl/ingest)",
    "error.invalidLocation": "{0} '{1}' is not a valid storage location (allowed: {2})",
    "error.invalidUrl": "{0} '{1}' is not a valid https URL",
    "error.invalidCron": "{0} '{1}' is not a valid cron expression (5-7 fields, e.g. 0 0 2 * * ?)",
    "error.invalidVersion": "{0} '{1}' is not a semantic version (e.g. 1.2.0)",
    "error.invalidJson": "{0} must be a JSON object",
    "error.invalidEmail": "E-mail '{0}' is not valid",
    "error.invalidTag": "Tag '{0}' is invalid (1-64 characters, e.g. team=bi)",
    "error.contentTooLarge": "The notebook source exceeds {0} bytes",
    "error.immutable": "'{0}' of '{1}' cannot be changed",
    "error.unknownScope": "Unknown scope '{0}' (allowed: {1})",
    "error.missingScope": "Missing scope '{0}'",
    "error.notOwner": "Only the owner or a user with scope '{0}' may do this",
    "error.roleScopes": "A role needs at least one scope",
    "error.userRoles": "A user needs at least one role",
    "error.passwordLength": "The password must have at least {0} characters",
    "error.passwordDigits": "The password must not consist of digits only",
    "error.passwordLong": "The password is too long",
    "error.requestJson": "The request body is not valid JSON",
    "error.requestObject": "The request body must be a JSON object",
    // ── business rules ─────────────────────────────────────────────────────
    "rule.workspaceNotRunning": "Workspace '{0}' is {1}: compute can only start in a running workspace",
    "rule.workspaceInUse": "Workspace '{0}' still contains {1} objects",
    "rule.workspaceTransition": "A workspace cannot change from '{0}' to '{1}'",
    "rule.otherWorkspace": "{0} '{1}' belongs to another workspace",
    "rule.nameExists": "{0} '{1}' already exists in workspace '{2}'",
    "rule.clusterTransition": "A cluster cannot change from '{0}' to '{1}'",
    "rule.clusterActive": "Cluster '{0}' is {1}: terminate it first",
    "rule.clusterInUse": "Cluster '{0}' is still used by {1} jobs",
    "rule.clusterUnavailable": "Cluster '{0}' is in state '{1}' and cannot run jobs",
    "rule.autoscaleRange": "With autoscaling the minimum workers ({0}) must not exceed the maximum ({1})",
    "rule.autoTermination": "Auto termination must be 0 (off) or between 10 and 43200 minutes",
    "rule.warehouseTransition": "A SQL warehouse cannot change from '{0}' to '{1}'",
    "rule.warehouseActive": "SQL warehouse '{0}' is {1}: stop it first",
    "rule.warehouseInUse": "SQL warehouse '{0}' is still used by {1} jobs",
    "rule.clusterRange": "The minimum number of clusters ({0}) must not exceed the maximum ({1})",
    "rule.autoStop": "Auto stop must be 0 (off) or at least {0} minutes",
    "rule.pathExists": "A notebook with the path '{0}' already exists in workspace '{1}'",
    "rule.notebookInUse": "Notebook '{0}' is still used by {1} jobs",
    "rule.notebookMissing": "Workspace '{1}' has no notebook with the path '{0}'",
    "rule.taskTarget": "A {0} task needs {1}",
    "rule.jobPaused": "Job '{0}' is paused",
    "rule.jobHasActiveRuns": "Job '{0}' still has {1} active runs",
    "rule.runTransition": "A run cannot change from '{0}' to '{1}'",
    "rule.runActive": "Run '{0}' is {1}: cancel it first",
    "rule.retryState": "Only failed or timed-out runs can be retried (run '{0}' is {1})",
    "rule.retryLimit": "Run '{0}' has reached the retry limit of its job ({1})",
    "rule.tableExists": "Table '{0}' already exists",
    "rule.externalNeedsLocation": "An external table needs a storage location",
    "rule.managedNoLocation": "A managed table or a view must not have a storage location",
    "rule.viewNeedsDefinition": "A view needs a definition (SQL query)",
    "rule.experimentInUse": "Experiment '{0}' is still referenced by {1} models",
    "rule.modelInProduction": "Model '{0}' is in production: archive it first",
    "rule.stageTransition": "A model cannot change from stage '{0}' to '{1}'",
    "rule.seedNotEmpty": "Tenant '{0}' already has workspaces: demo content needs an empty tenant",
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
    "term.workspace": "Arbeitsbereich",
    "term.cluster": "Cluster",
    "term.warehouse": "SQL-Warehouse",
    "term.notebook": "Notebook",
    "term.job": "Job",
    "term.run": "Joblauf",
    "term.table": "Tabelle",
    "term.dataProduct": "Datenprodukt",
    "term.experiment": "Experiment",
    "term.model": "Modell",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    "field.id": "ID",
    "field.artifactLocation": "Artefaktablage",
    "field.autoStopMinutes": "Automatischer Stopp (Minuten)",
    "field.autoTerminationMinutes": "Automatische Beendigung (Minuten)",
    "field.autoscaleMaxWorkers": "Maximale Worker",
    "field.autoscaleMinWorkers": "Minimale Worker",
    "field.catalogName": "Katalog",
    "field.cloudProvider": "Cloud-Anbieter",
    "field.clusterId": "Cluster",
    "field.clusterType": "Clustertyp",
    "field.columns": "Spalten",
    "field.comment": "Kommentar",
    "field.content": "Quelltext",
    "field.credentialId": "Zugangsdaten",
    "field.date": "Datum",
    "field.description": "Beschreibung",
    "field.details": "Details",
    "field.displayName": "Anzeigename",
    "field.driverNodeType": "Knotentyp des Treibers",
    "field.email": "E-Mail",
    "field.emailOnFailure": "E-Mail bei Fehler",
    "field.entryPoint": "Einstiegspunkt",
    "field.eventType": "Ereignisart",
    "field.experimentId": "Experiment",
    "field.format": "Format",
    "field.jobId": "Job",
    "field.language": "Sprache",
    "field.lifecycleStage": "Lebenszyklus",
    "field.maxClusters": "Maximale Cluster",
    "field.maxConcurrentRuns": "Maximale parallele Läufe",
    "field.maxRetries": "Maximale Wiederholungen",
    "field.message": "Meldung",
    "field.minClusters": "Minimale Cluster",
    "field.name": "Name",
    "field.nodeType": "Knotentyp der Worker",
    "field.notebookPath": "Notebook-Pfad",
    "field.numWorkers": "Worker",
    "field.parameters": "Parameter",
    "field.password": "Kennwort",
    "field.path": "Pfad",
    "field.provider": "Anbieter",
    "field.region": "Region",
    "field.retryIntervalSeconds": "Wiederholungsabstand (Sekunden)",
    "field.roleId": "Rolle",
    "field.schedule": "Zeitplan",
    "field.schemaName": "Schema",
    "field.shareMode": "Freigabemodus",
    "field.size": "Größe",
    "field.source": "Quelle",
    "field.sourceSystem": "Quellsystem",
    "field.sparkVersion": "Spark-Version",
    "field.stage": "Stufe",
    "field.state": "Zustand",
    "field.stateMessage": "Zustandsmeldung",
    "field.status": "Status",
    "field.storageLocation": "Speicherort",
    "field.storageRoot": "Speicherwurzel",
    "field.subject": "Objekt",
    "field.tableName": "Tabelle",
    "field.tableType": "Tabellentyp",
    "field.tags": "Tags",
    "field.targetCatalog": "Zielkatalog",
    "field.targetSchema": "Zielschema",
    "field.taskType": "Aufgabentyp",
    "field.tenant": "Mandant",
    "field.tier": "Edition",
    "field.timeoutSeconds": "Zeitlimit (Sekunden)",
    "field.timezone": "Zeitzone",
    "field.url": "URL",
    "field.userName": "Benutzername",
    "field.value": "Wert",
    "field.version": "Version",
    "field.viewDefinition": "View-Definition",
    "field.warehouseId": "SQL-Warehouse",
    "field.warehouseType": "Warehouse-Typ",
    "field.workspaceId": "Arbeitsbereich",
    "error.notFound": "{0} '{1}' wurde nicht gefunden",
    "error.exists": "{0} '{1}' existiert bereits",
    "error.required": "{0} ist erforderlich",
    "error.tooLong": "{0} darf höchstens {1} Zeichen lang sein",
    "error.range": "{0} muss zwischen {1} und {2} liegen",
    "error.invalidId": "{0} '{1}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
    "error.invalidIdentifier": "{0} '{1}' ist kein gültiger Name (ein Buchstabe oder '_', dann Buchstaben, Ziffern oder '_')",
    "error.invalidPath": "{0} '{1}' ist kein gültiger Arbeitsbereichspfad (absolut, z. B. /Repos/etl/ingest)",
    "error.invalidLocation": "{0} '{1}' ist kein gültiger Speicherort (erlaubt: {2})",
    "error.invalidUrl": "{0} '{1}' ist keine gültige https-URL",
    "error.invalidCron": "{0} '{1}' ist kein gültiger Cron-Ausdruck (5-7 Felder, z. B. 0 0 2 * * ?)",
    "error.invalidVersion": "{0} '{1}' ist keine semantische Version (z. B. 1.2.0)",
    "error.invalidJson": "{0} muss ein JSON-Objekt sein",
    "error.invalidEmail": "E-Mail-Adresse '{0}' ist ungültig",
    "error.invalidTag": "Tag '{0}' ist ungültig (1-64 Zeichen, z. B. team=bi)",
    "error.contentTooLarge": "Der Notebook-Quelltext überschreitet {0} Bytes",
    "error.immutable": "'{0}' von '{1}' kann nicht geändert werden",
    "error.unknownScope": "Unbekannter Scope '{0}' (erlaubt: {1})",
    "error.missingScope": "Fehlende Berechtigung (Scope) '{0}'",
    "error.notOwner": "Nur der Eigentümer oder ein Benutzer mit dem Scope '{0}' darf das",
    "error.roleScopes": "Eine Rolle benötigt mindestens einen Scope",
    "error.userRoles": "Ein Benutzer benötigt mindestens eine Rolle",
    "error.passwordLength": "Das Kennwort muss mindestens {0} Zeichen lang sein",
    "error.passwordDigits": "Das Kennwort darf nicht nur aus Ziffern bestehen",
    "error.passwordLong": "Das Kennwort ist zu lang",
    "error.requestJson": "Der Request-Body ist kein gültiges JSON",
    "error.requestObject": "Der Request-Body muss ein JSON-Objekt sein",
    "rule.workspaceNotRunning": "Arbeitsbereich '{0}' ist {1}: Rechenressourcen starten nur in einem laufenden Arbeitsbereich",
    "rule.workspaceInUse": "Arbeitsbereich '{0}' enthält noch {1} Objekte",
    "rule.workspaceTransition": "Ein Arbeitsbereich kann nicht von '{0}' nach '{1}' wechseln",
    "rule.otherWorkspace": "{0} '{1}' gehört zu einem anderen Arbeitsbereich",
    "rule.nameExists": "{0} '{1}' existiert bereits im Arbeitsbereich '{2}'",
    "rule.clusterTransition": "Ein Cluster kann nicht von '{0}' nach '{1}' wechseln",
    "rule.clusterActive": "Cluster '{0}' ist {1}: beenden Sie ihn zuerst",
    "rule.clusterInUse": "Cluster '{0}' wird noch von {1} Jobs verwendet",
    "rule.clusterUnavailable": "Cluster '{0}' ist im Zustand '{1}' und kann keine Jobs ausführen",
    "rule.autoscaleRange": "Bei Autoskalierung dürfen die minimalen Worker ({0}) das Maximum ({1}) nicht überschreiten",
    "rule.autoTermination": "Die automatische Beendigung muss 0 (aus) oder zwischen 10 und 43200 Minuten sein",
    "rule.warehouseTransition": "Ein SQL-Warehouse kann nicht von '{0}' nach '{1}' wechseln",
    "rule.warehouseActive": "SQL-Warehouse '{0}' ist {1}: stoppen Sie es zuerst",
    "rule.warehouseInUse": "SQL-Warehouse '{0}' wird noch von {1} Jobs verwendet",
    "rule.clusterRange": "Die minimale Clusteranzahl ({0}) darf das Maximum ({1}) nicht überschreiten",
    "rule.autoStop": "Der automatische Stopp muss 0 (aus) oder mindestens {0} Minuten sein",
    "rule.pathExists": "Ein Notebook mit dem Pfad '{0}' existiert bereits im Arbeitsbereich '{1}'",
    "rule.notebookInUse": "Notebook '{0}' wird noch von {1} Jobs verwendet",
    "rule.notebookMissing": "Arbeitsbereich '{1}' hat kein Notebook mit dem Pfad '{0}'",
    "rule.taskTarget": "Eine Aufgabe vom Typ {0} benötigt {1}",
    "rule.jobPaused": "Job '{0}' ist pausiert",
    "rule.jobHasActiveRuns": "Job '{0}' hat noch {1} aktive Läufe",
    "rule.runTransition": "Ein Lauf kann nicht von '{0}' nach '{1}' wechseln",
    "rule.runActive": "Lauf '{0}' ist {1}: brechen Sie ihn zuerst ab",
    "rule.retryState": "Nur fehlgeschlagene oder abgelaufene Läufe können wiederholt werden (Lauf '{0}' ist {1})",
    "rule.retryLimit": "Lauf '{0}' hat die Wiederholungsgrenze seines Jobs erreicht ({1})",
    "rule.tableExists": "Tabelle '{0}' existiert bereits",
    "rule.externalNeedsLocation": "Eine externe Tabelle benötigt einen Speicherort",
    "rule.managedNoLocation": "Eine verwaltete Tabelle oder ein View darf keinen Speicherort haben",
    "rule.viewNeedsDefinition": "Ein View benötigt eine Definition (SQL-Abfrage)",
    "rule.experimentInUse": "Experiment '{0}' wird noch von {1} Modellen referenziert",
    "rule.modelInProduction": "Modell '{0}' ist produktiv: archivieren Sie es zuerst",
    "rule.stageTransition": "Ein Modell kann nicht von Stufe '{0}' nach '{1}' wechseln",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Arbeitsbereiche: Demo-Inhalte benötigen einen leeren Mandanten",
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
  assert(renderMessage("fr", "error.notFound", ["@term.run", "r1"]) == "Job run 'r1' not found");
  assert(renderMessage("de", "error.notFound", ["@term.workspace", "w1"]) == "Arbeitsbereich 'w1' wurde nicht gefunden");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
