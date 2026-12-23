/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.page" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.datasphere_composer.domain.exceptions.messages;

import uim.platform.datasphere_composer;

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
    // ── composition: providers, data products, rules, configurations, runs ────────
    "term.provider": "Data provider",
    "term.product": "Data product",
    "term.rule": "Unification rule",
    "term.config": "Source configuration",
    "term.mapping": "Attribute mapping",
    "term.record": "Source record",
    "term.profile": "Customer profile",
    "term.run": "Composition run",
    "field.active": "Active",
    "field.attributes": "Attributes",
    "field.configId": "Source configuration",
    "field.connectionUrl": "Connection URL",
    "field.dataProductId": "Data product",
    "field.dataProductIds": "Data products",
    "field.dataType": "Data type",
    "field.delimiter": "Delimiter",
    "field.disabledRuleIds": "Disabled rules",
    "field.enabled": "Enabled",
    "field.externalId": "External ID",
    "field.identifierAttributes": "Identifier attributes",
    "field.identifierMappings": "Identifier mappings",
    "field.matchThreshold": "Match threshold",
    "field.maxDataProducts": "Max. data products",
    "field.maxRunsPerDay": "Max. runs per day",
    "field.model": "Model",
    "field.namespace": "Namespace",
    "field.preventMerge": "Prevent merge",
    "field.priority": "Priority",
    "field.providerId": "Data provider",
    "field.qualityRank": "Quality rank",
    "field.records": "Records",
    "field.region": "Region",
    "field.ruleAttributeName": "Rule attribute",
    "field.schema": "Schema",
    "field.schemaVersion": "Schema version",
    "field.sortOrder": "Order",
    "field.sourceAttributeName": "Source attribute",
    "field.sourceDataType": "Source data type",
    "field.systemType": "System type",
    "field.targetAttributeName": "Target attribute",
    "field.targetDataType": "Target data type",
    "field.timestampField": "Timestamp attribute",
    "field.timestampFormat": "Timestamp format",
    "field.timestampPattern": "Timestamp pattern",
    "field.transformation": "Transformation",
    "field.transformationParameter": "Transformation parameter",
    "field.transformationType": "Transformation",
    "field.triggerMerge": "Trigger merge",
    "field.unique": "Unique",
    "error.invalidRoute": "Route '{0}' is invalid (\"/\" or segments such as /orders/:id)",
    "error.invalidVersion": "Version '{0}' is invalid (e.g. 1.0.0 or 2.1.0-beta)",
    "error.invalidLanguage": "Language '{0}' is invalid (e.g. en or de-DE)",
    "error.invalidUrl": "{0} '{1}' is not a valid address (http:// or https://)",
    "error.invalidJson": "{0} is not valid JSON",
    "error.jsonObject": "{0} must be a JSON object",
    "error.jsonArray": "{0} must be a JSON array",
    "error.jsonDepth": "{0} is nested too deeply (at most {1} levels)",
    "error.secret": "A stored secret cannot be read (was the secret key changed?)",
    "error.attributeName": "Every schema attribute needs a name",
    "error.attributeTwice": "The schema attribute '{0}' is defined twice",
    "error.ruleAttributes": "A unification rule needs at least one identifier attribute",
    "error.ruleAttributesMax": "A unification rule has at most {0} identifier attributes",
    "error.mergeConflict": "A rule either triggers or prevents merges, not both",
    "error.identifierMapping": "Every identifier mapping needs a source attribute and a rule attribute",
    "error.recordsArray": "The records must be a JSON array of objects",
    "error.ingestLimit": "At most {0} records can be ingested at once",
    "rule.quotaDataProducts": "The plan of tenant '{0}' allows {1} data products",
    "rule.quotaRuns": "The plan of tenant '{0}' allows {1} composition runs per day",
    "rule.seedNotEmpty": "Tenant '{0}' already has providers or rules: demo content needs an empty tenant",
    "rule.providerInUse": "Data provider '{0}' still has {1} data products",
    "rule.configExists": "Data product '{0}' already has the source configuration '{1}'",
    "rule.mappingExists": "The mapping '{0}' already exists in this source configuration",
    "finding.noProducts": "No data product can take part (enabled, active, with an active provider and a source configuration)",
    "finding.noRules": "There is no active unification rule",
    "finding.unknownProduct": "The data product '{0}' does not exist",
    "finding.productInactive": "Data product '{0}' is disabled or not active and is left out",
    "finding.providerInactive": "Data product '{0}' is left out: its provider '{1}' is not active",
    "finding.productWithoutConfig": "Data product '{0}' has no source configuration and is left out",
    "finding.configDisabled": "Source configuration '{0}' of '{1}' is disabled",
    "finding.configWithoutMappings": "Source configuration '{0}' has no active attribute mapping",
    "finding.emptyProduct": "Data product '{0}' has no records",
    "finding.ruleAttributeUnmapped": "No source supplies the identifier '{1}' of rule '{0}'",
    "finding.unknownRule": "Source configuration '{0}' maps identifiers onto the unknown rule '{1}'",
    "notification.runFailed": "The last composition run failed",
    "notification.runFailedText": "The check found {0} errors. Open the run to see them.",
    "notification.profilesOutdated": "Customer profiles are outdated",
    "notification.profilesOutdatedText": "The configuration or the records changed since the last run. Start a run.",
    "notification.neverComposed": "No customer profiles yet",
    "notification.neverComposedText": "Configure the sources and start the first composition run.",
    "quota.dataProducts": "data products",
    "quota.runsPerDay": "runs per day",
    "change.provider.created": "Data provider created",
    "change.provider.updated": "Data provider changed",
    "change.provider.deleted": "Data provider deleted",
    "change.product.created": "Data product created",
    "change.product.updated": "Data product changed",
    "change.product.deleted": "Data product deleted",
    "change.rule.created": "Unification rule created",
    "change.rule.updated": "Unification rule changed",
    "change.rule.deleted": "Unification rule deleted",
    "change.config.created": "Source configuration created",
    "change.config.updated": "Source configuration changed",
    "change.config.deleted": "Source configuration deleted",
    "change.mapping.created": "Attribute mapping created",
    "change.mapping.updated": "Attribute mapping changed",
    "change.mapping.deleted": "Attribute mapping deleted",
    "change.record.ingested": "Records ingested",
    "change.run.completed": "Composition run completed",
    "change.run.failed": "Composition run failed",
    "change.run.deleted": "Composition run deleted",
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
    // ── composition: providers, data products, rules, configurations, runs ────────
    "term.provider": "Datenanbieter",
    "term.product": "Datenprodukt",
    "term.rule": "Vereinheitlichungsregel",
    "term.config": "Quellkonfiguration",
    "term.mapping": "Attributzuordnung",
    "term.record": "Quelldatensatz",
    "term.profile": "Kundenprofil",
    "term.run": "Kompositionslauf",
    "field.active": "Aktiv",
    "field.attributes": "Attribute",
    "field.configId": "Quellkonfiguration",
    "field.connectionUrl": "Verbindungs-URL",
    "field.dataProductId": "Datenprodukt",
    "field.dataProductIds": "Datenprodukte",
    "field.dataType": "Datentyp",
    "field.delimiter": "Trennzeichen",
    "field.disabledRuleIds": "Deaktivierte Regeln",
    "field.enabled": "Eingeschaltet",
    "field.externalId": "Externe ID",
    "field.identifierAttributes": "Identifikationsattribute",
    "field.identifierMappings": "Identifikatorzuordnungen",
    "field.matchThreshold": "Übereinstimmungsschwelle",
    "field.maxDataProducts": "Max. Datenprodukte",
    "field.maxRunsPerDay": "Max. Läufe pro Tag",
    "field.model": "Modell",
    "field.namespace": "Namensraum",
    "field.preventMerge": "Zusammenführung verhindern",
    "field.priority": "Priorität",
    "field.providerId": "Datenanbieter",
    "field.qualityRank": "Qualitätsrang",
    "field.records": "Datensätze",
    "field.region": "Region",
    "field.ruleAttributeName": "Regelattribut",
    "field.schema": "Schema",
    "field.schemaVersion": "Schemaversion",
    "field.sortOrder": "Reihenfolge",
    "field.sourceAttributeName": "Quellattribut",
    "field.sourceDataType": "Quelldatentyp",
    "field.systemType": "Systemtyp",
    "field.targetAttributeName": "Zielattribut",
    "field.targetDataType": "Zieldatentyp",
    "field.timestampField": "Zeitstempelattribut",
    "field.timestampFormat": "Zeitstempelformat",
    "field.timestampPattern": "Zeitstempelmuster",
    "field.transformation": "Transformation",
    "field.transformationParameter": "Transformationsparameter",
    "field.transformationType": "Transformation",
    "field.triggerMerge": "Zusammenführung auslösen",
    "field.unique": "Eindeutig",
    "error.invalidRoute": "Route '{0}' ist ungültig (\"/\" oder Segmente wie /orders/:id)",
    "error.invalidVersion": "Version '{0}' ist ungültig (z. B. 1.0.0 oder 2.1.0-beta)",
    "error.invalidLanguage": "Sprache '{0}' ist ungültig (z. B. en oder de-DE)",
    "error.invalidUrl": "{0} '{1}' ist keine gültige Adresse (http:// oder https://)",
    "error.invalidJson": "{0} ist kein gültiges JSON",
    "error.jsonObject": "{0} muss ein JSON-Objekt sein",
    "error.jsonArray": "{0} muss ein JSON-Array sein",
    "error.jsonDepth": "{0} ist zu tief geschachtelt (höchstens {1} Ebenen)",
    "error.secret": "Ein gespeichertes Geheimnis kann nicht gelesen werden (wurde der Schlüssel geändert?)",
    "error.attributeName": "Jedes Schemaattribut braucht einen Namen",
    "error.attributeTwice": "Das Schemaattribut '{0}' ist doppelt definiert",
    "error.ruleAttributes": "Eine Vereinheitlichungsregel braucht mindestens ein Identifikationsattribut",
    "error.ruleAttributesMax": "Eine Vereinheitlichungsregel hat höchstens {0} Identifikationsattribute",
    "error.mergeConflict": "Eine Regel löst Zusammenführungen aus oder verhindert sie, nicht beides",
    "error.identifierMapping": "Jede Identifikatorzuordnung braucht ein Quellattribut und ein Regelattribut",
    "error.recordsArray": "Die Datensätze müssen ein JSON-Array von Objekten sein",
    "error.ingestLimit": "Es können höchstens {0} Datensätze auf einmal übernommen werden",
    "rule.quotaDataProducts": "Der Tarif des Mandanten '{0}' erlaubt {1} Datenprodukte",
    "rule.quotaRuns": "Der Tarif des Mandanten '{0}' erlaubt {1} Kompositionsläufe pro Tag",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Anbieter oder Regeln: Demoinhalte brauchen einen leeren Mandanten",
    "rule.providerInUse": "Datenanbieter '{0}' hat noch {1} Datenprodukte",
    "rule.configExists": "Datenprodukt '{0}' hat bereits die Quellkonfiguration '{1}'",
    "rule.mappingExists": "Die Zuordnung '{0}' gibt es in dieser Quellkonfiguration bereits",
    "finding.noProducts": "Kein Datenprodukt kann teilnehmen (eingeschaltet, aktiv, mit aktivem Anbieter und Quellkonfiguration)",
    "finding.noRules": "Es gibt keine aktive Vereinheitlichungsregel",
    "finding.unknownProduct": "Das Datenprodukt '{0}' existiert nicht",
    "finding.productInactive": "Datenprodukt '{0}' ist ausgeschaltet oder nicht aktiv und wird ausgelassen",
    "finding.providerInactive": "Datenprodukt '{0}' wird ausgelassen: sein Anbieter '{1}' ist nicht aktiv",
    "finding.productWithoutConfig": "Datenprodukt '{0}' hat keine Quellkonfiguration und wird ausgelassen",
    "finding.configDisabled": "Quellkonfiguration '{0}' von '{1}' ist ausgeschaltet",
    "finding.configWithoutMappings": "Quellkonfiguration '{0}' hat keine aktive Attributzuordnung",
    "finding.emptyProduct": "Datenprodukt '{0}' hat keine Datensätze",
    "finding.ruleAttributeUnmapped": "Keine Quelle liefert den Identifikator '{1}' der Regel '{0}'",
    "finding.unknownRule": "Quellkonfiguration '{0}' ordnet Identifikatoren der unbekannten Regel '{1}' zu",
    "notification.runFailed": "Der letzte Kompositionslauf ist fehlgeschlagen",
    "notification.runFailedText": "Die Prüfung hat {0} Fehler gefunden. Öffnen Sie den Lauf, um sie zu sehen.",
    "notification.profilesOutdated": "Kundenprofile sind veraltet",
    "notification.profilesOutdatedText": "Konfiguration oder Datensätze haben sich seit dem letzten Lauf geändert. Starten Sie einen Lauf.",
    "notification.neverComposed": "Noch keine Kundenprofile",
    "notification.neverComposedText": "Konfigurieren Sie die Quellen und starten Sie den ersten Kompositionslauf.",
    "quota.dataProducts": "Datenprodukte",
    "quota.runsPerDay": "Läufe pro Tag",
    "change.provider.created": "Datenanbieter angelegt",
    "change.provider.updated": "Datenanbieter geändert",
    "change.provider.deleted": "Datenanbieter gelöscht",
    "change.product.created": "Datenprodukt angelegt",
    "change.product.updated": "Datenprodukt geändert",
    "change.product.deleted": "Datenprodukt gelöscht",
    "change.rule.created": "Vereinheitlichungsregel angelegt",
    "change.rule.updated": "Vereinheitlichungsregel geändert",
    "change.rule.deleted": "Vereinheitlichungsregel gelöscht",
    "change.config.created": "Quellkonfiguration angelegt",
    "change.config.updated": "Quellkonfiguration geändert",
    "change.config.deleted": "Quellkonfiguration gelöscht",
    "change.mapping.created": "Attributzuordnung angelegt",
    "change.mapping.updated": "Attributzuordnung geändert",
    "change.mapping.deleted": "Attributzuordnung gelöscht",
    "change.record.ingested": "Datensätze übernommen",
    "change.run.completed": "Kompositionslauf abgeschlossen",
    "change.run.failed": "Kompositionslauf fehlgeschlagen",
    "change.run.deleted": "Kompositionslauf gelöscht",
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
  assert(renderMessage("fr", "error.notFound", ["@term.rule", "ZX"]) == "Unification rule 'ZX' not found");
  assert(renderMessage("de", "error.notFound", ["@term.profile", "j1"]) == "Kundenprofil 'j1' wurde nicht gefunden");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(renderMessage("en", "error.required", ["@home"]) == "@home is required", "only catalog keys are translated");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
