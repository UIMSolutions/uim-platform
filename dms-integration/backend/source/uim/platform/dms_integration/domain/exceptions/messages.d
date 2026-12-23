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
module uim.platform.dms_integration.domain.exceptions.messages;

import uim.platform.dms_integration;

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
    "rule.documentContent": "'{0}' is the content of a document; delete the document instead",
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
    // ── document management ────────────────────────────────────────────────────
    "term.repository": "Repository",
    "term.folder": "Folder",
    "term.document": "Document",
    "term.documentVersion": "Version",
    "term.permission": "Permission",
    "terms.folders": "folders",
    "terms.documents": "documents",
    "field.repositoryId": "Repository",
    "field.folderId": "Folder",
    "field.parentFolderId": "Parent folder",
    "field.documentId": "Document",
    "field.repositoryType": "Repository type",
    "field.cmisVersion": "CMIS version",
    "field.externalUrl": "CMIS address",
    "field.externalRepositoryId": "External repository ID",
    "field.technicalUser": "Technical user",
    "field.capacityLimitBytes": "Capacity limit",
    "field.allowedMimeTypes": "Allowed MIME types",
    "field.lastCheckedAt": "Last check",
    "field.lastError": "Last problem",
    "field.documentType": "Document type",
    "field.confidentiality": "Confidentiality",
    "field.tags": "Tags",
    "field.validFrom": "Valid from",
    "field.validTo": "Valid to",
    "field.externalId": "External ID",
    "field.versionLabel": "Version",
    "field.comment": "Comment",
    "field.principalType": "Principal type",
    "field.principalId": "Principal",
    "field.level": "Permission",
    "field.depth": "Folder level",
    "field.maxRepositories": "Max. repositories",
    "field.maxDocuments": "Max. documents",
    "error.controlCharacters": "{0} must not contain control characters",
    "error.invalidAddress": "{0} '{1}' is not a valid address (allowed: {2})",
    "error.tooMany": "{0}: at most {1} entries are allowed",
    "error.duplicateLabels": "{0} contain empty or duplicate entries",
    "error.invalidFolderName": "'{0}' is not a valid folder name",
    "error.validityRange": "The validity ends ({1}) before it starts ({0})",
    "error.oneTarget": "A permission is about a repository, one folder or one document",
    "error.everyoneNoPrincipal": "A permission for everyone has no principal",
    "error.noContent": "Document '{0}' has no content",
    "rule.managedNoAddress": "Repository '{0}' is managed by the service and has no CMIS address",
    "rule.folderCycle": "Folder '{0}' cannot be moved into itself or one of its sub folders",
    "rule.folderDepth": "Folders can be nested at most {0} levels deep",
    "rule.folderRepository": "Folder '{0}' belongs to another repository",
    "rule.folderNotEmpty": "Folder '{0}' still contains {1} sub folders and {2} documents",
    "rule.systemFolder": "System folder '{0}' is maintained by administrators only",
    "rule.folderReadOnly": "Folder '{0}' is read only",
    "rule.repositoryInUse": "Repository '{0}' still contains {1} folders and {2} documents",
    "rule.repositoryNotWritable": "Repository '{0}' is {1}; its content cannot be changed",
    "rule.activateStatus": "Document '{0}' cannot be released from status {1}",
    "rule.notActive": "Document '{0}' is not active",
    "rule.alreadyArchived": "Document '{0}' is already archived",
    "rule.notArchived": "Document '{0}' is not archived",
    "rule.archivedReadOnly": "Document '{0}' is archived and cannot be changed",
    "rule.checkedOutByOther": "Document '{0}' is checked out by {1}",
    "rule.alreadyCheckedOut": "Document '{0}' is already checked out",
    "rule.notCheckedOut": "Document '{0}' is not checked out",
    "rule.checkedOutStatus": "Document '{0}' is checked out; check it in first",
    "rule.mimeTypeNotAllowed": "Repository '{0}' does not accept files of type {1}",
    "rule.capacityExceeded": "Repository '{0}' would exceed its capacity of {1} bytes",
    "rule.quotaRepositories": "Tenant '{0}' may have at most {1} repositories",
    "rule.quotaDocuments": "Tenant '{0}' may have at most {1} documents",
    "rule.permissionExists": "{0} already has a permission on this {1}",
    "rule.permissionTarget": "{0} '{1}' does not belong to repository '{2}'",
    "rule.accessDenied": "You have no permission to change document '{0}'",
    "rule.seedNotEmpty": "Tenant '{0}' already has content; demo data is only created in an empty tenant",
    "check.inactive": "Repository '{0}' is switched off",
    "check.noAddress": "Repository '{0}' has no CMIS address",
    "check.insecure": "Repository '{0}': the CMIS address must use https",
    "check.noCmisVersion": "Repository '{0}' needs a CMIS version",
    "check.noCredential": "Repository '{0}' needs a technical user",
    "check.failed": "{0}",
    "notification.repositoryError": "Repository '{0}' cannot be reached",
    "notification.repositoryErrorText": "Check the CMIS address and the credential of the repository.",
    "notification.checkedOut": "{0} documents are checked out by you for a long time",
    "notification.checkedOutText": "Checked out for more than {0} days: check them in or cancel the check-out.",
    "notification.checkedOutOthers": "Document '{0}' is checked out by {1} since {2}",
    "notification.checkedOutOthersText": "Ask the user to check it in, or cancel the check-out.",
    "notification.expiring": "Document '{0}' expires on {1}",
    "notification.expiringText": "Renew it with a new version or let it become obsolete.",
    "notification.expired": "{0} active documents have expired",
    "notification.expiredText": "The housekeeping marks them obsolete.",
    "notification.capacity": "Repository '{0}' is nearly full",
    "notification.capacityText": "{1} of {2} bytes used ({0} %).",
    "change.repository.created": "Repository created",
    "change.repository.updated": "Repository changed",
    "change.repository.deleted": "Repository deleted",
    "change.repository.check.failed": "Repository check failed",
    "change.folder.created": "Folder created",
    "change.folder.updated": "Folder changed",
    "change.folder.deleted": "Folder deleted",
    "change.document.created": "Document created",
    "change.document.updated": "Document changed",
    "change.document.deleted": "Document deleted",
    "change.document.contentUpdated": "New content uploaded",
    "change.document.checkedOut": "Document checked out",
    "change.document.checkedIn": "Document checked in",
    "change.document.checkOutCancelled": "Check-out cancelled",
    "change.document.activated": "Document released",
    "change.document.obsoleted": "Document obsolete",
    "change.document.archived": "Document archived",
    "change.document.restored": "Document restored",
    "change.permission.created": "Permission granted",
    "change.permission.updated": "Permission changed",
    "change.permission.deleted": "Permission revoked",
    "enum.active": "active",
    "enum.inactive": "inactive",
    "enum.maintenance": "maintenance",
    "enum.draft": "draft",
    "enum.obsolete": "obsolete",
    "enum.archived": "archived",
    "enum.suspended": "suspended",
    "quota.repositories": "repositories",
    "quota.documents": "documents",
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
    "rule.documentContent": "'{0}' ist der Inhalt eines Dokuments; löschen Sie stattdessen das Dokument",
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
    // ── document management ────────────────────────────────────────────────────
    "term.repository": "Repository",
    "term.folder": "Ordner",
    "term.document": "Dokument",
    "term.documentVersion": "Version",
    "term.permission": "Berechtigung",
    "terms.folders": "Ordner",
    "terms.documents": "Dokumente",
    "field.repositoryId": "Repository",
    "field.folderId": "Ordner",
    "field.parentFolderId": "Übergeordneter Ordner",
    "field.documentId": "Dokument",
    "field.repositoryType": "Repository-Typ",
    "field.cmisVersion": "CMIS-Version",
    "field.externalUrl": "CMIS-Adresse",
    "field.externalRepositoryId": "Externe Repository-ID",
    "field.technicalUser": "Technischer Benutzer",
    "field.capacityLimitBytes": "Kapazitätsgrenze",
    "field.allowedMimeTypes": "Erlaubte MIME-Typen",
    "field.lastCheckedAt": "Letzte Prüfung",
    "field.lastError": "Letztes Problem",
    "field.documentType": "Dokumentart",
    "field.confidentiality": "Vertraulichkeit",
    "field.tags": "Schlagwörter",
    "field.validFrom": "Gültig ab",
    "field.validTo": "Gültig bis",
    "field.externalId": "Externe ID",
    "field.versionLabel": "Version",
    "field.comment": "Kommentar",
    "field.principalType": "Art des Berechtigten",
    "field.principalId": "Berechtigter",
    "field.level": "Berechtigung",
    "field.depth": "Ordnerebene",
    "field.maxRepositories": "Max. Repositorys",
    "field.maxDocuments": "Max. Dokumente",
    "error.controlCharacters": "{0} darf keine Steuerzeichen enthalten",
    "error.invalidAddress": "{0} '{1}' ist keine gültige Adresse (erlaubt: {2})",
    "error.tooMany": "{0}: höchstens {1} Einträge sind erlaubt",
    "error.duplicateLabels": "{0} enthalten leere oder doppelte Einträge",
    "error.invalidFolderName": "'{0}' ist kein gültiger Ordnername",
    "error.validityRange": "Die Gültigkeit endet ({1}) vor ihrem Beginn ({0})",
    "error.oneTarget": "Eine Berechtigung gilt für ein Repository, einen Ordner oder ein Dokument",
    "error.everyoneNoPrincipal": "Eine Berechtigung für alle hat keinen Berechtigten",
    "error.noContent": "Das Dokument '{0}' hat keinen Inhalt",
    "rule.managedNoAddress": "Das Repository '{0}' wird vom Service verwaltet und hat keine CMIS-Adresse",
    "rule.folderCycle": "Der Ordner '{0}' kann nicht in sich selbst oder einen seiner Unterordner verschoben werden",
    "rule.folderDepth": "Ordner können höchstens {0} Ebenen tief verschachtelt werden",
    "rule.folderRepository": "Der Ordner '{0}' gehört zu einem anderen Repository",
    "rule.folderNotEmpty": "Der Ordner '{0}' enthält noch {1} Unterordner und {2} Dokumente",
    "rule.systemFolder": "Der Systemordner '{0}' wird nur von Administratoren gepflegt",
    "rule.folderReadOnly": "Der Ordner '{0}' ist schreibgeschützt",
    "rule.repositoryInUse": "Das Repository '{0}' enthält noch {1} Ordner und {2} Dokumente",
    "rule.repositoryNotWritable": "Das Repository '{0}' ist im Status {1}; sein Inhalt kann nicht geändert werden",
    "rule.activateStatus": "Das Dokument '{0}' kann aus dem Status {1} nicht freigegeben werden",
    "rule.notActive": "Das Dokument '{0}' ist nicht aktiv",
    "rule.alreadyArchived": "Das Dokument '{0}' ist bereits archiviert",
    "rule.notArchived": "Das Dokument '{0}' ist nicht archiviert",
    "rule.archivedReadOnly": "Das Dokument '{0}' ist archiviert und kann nicht geändert werden",
    "rule.checkedOutByOther": "Das Dokument '{0}' ist von {1} ausgecheckt",
    "rule.alreadyCheckedOut": "Das Dokument '{0}' ist bereits ausgecheckt",
    "rule.notCheckedOut": "Das Dokument '{0}' ist nicht ausgecheckt",
    "rule.checkedOutStatus": "Das Dokument '{0}' ist ausgecheckt; checken Sie es zuerst ein",
    "rule.mimeTypeNotAllowed": "Das Repository '{0}' nimmt keine Dateien vom Typ {1} an",
    "rule.capacityExceeded": "Das Repository '{0}' würde seine Kapazität von {1} Bytes überschreiten",
    "rule.quotaRepositories": "Der Mandant '{0}' darf höchstens {1} Repositorys haben",
    "rule.quotaDocuments": "Der Mandant '{0}' darf höchstens {1} Dokumente haben",
    "rule.permissionExists": "{0} hat bereits eine Berechtigung auf dieses Objekt ({1})",
    "rule.permissionTarget": "{0} '{1}' gehört nicht zum Repository '{2}'",
    "rule.accessDenied": "Sie haben keine Berechtigung, das Dokument '{0}' zu ändern",
    "rule.seedNotEmpty": "Der Mandant '{0}' hat bereits Inhalte; Demodaten werden nur in einem leeren Mandanten angelegt",
    "check.inactive": "Das Repository '{0}' ist ausgeschaltet",
    "check.noAddress": "Das Repository '{0}' hat keine CMIS-Adresse",
    "check.insecure": "Repository '{0}': die CMIS-Adresse muss https verwenden",
    "check.noCmisVersion": "Das Repository '{0}' braucht eine CMIS-Version",
    "check.noCredential": "Das Repository '{0}' braucht einen technischen Benutzer",
    "check.failed": "{0}",
    "notification.repositoryError": "Das Repository '{0}' ist nicht erreichbar",
    "notification.repositoryErrorText": "Prüfen Sie die CMIS-Adresse und die Anmeldedaten des Repositorys.",
    "notification.checkedOut": "{0} Dokumente sind seit Langem von Ihnen ausgecheckt",
    "notification.checkedOutText": "Seit mehr als {0} Tagen ausgecheckt: checken Sie sie ein oder brechen Sie das Auschecken ab.",
    "notification.checkedOutOthers": "Das Dokument '{0}' ist seit {2} von {1} ausgecheckt",
    "notification.checkedOutOthersText": "Bitten Sie den Benutzer, es einzuchecken, oder brechen Sie das Auschecken ab.",
    "notification.expiring": "Das Dokument '{0}' läuft am {1} ab",
    "notification.expiringText": "Erneuern Sie es mit einer neuen Version oder lassen Sie es obsolet werden.",
    "notification.expired": "{0} aktive Dokumente sind abgelaufen",
    "notification.expiredText": "Die Systempflege setzt sie auf obsolet.",
    "notification.capacity": "Das Repository '{0}' ist fast voll",
    "notification.capacityText": "{1} von {2} Bytes belegt ({0} %).",
    "change.repository.created": "Repository angelegt",
    "change.repository.updated": "Repository geändert",
    "change.repository.deleted": "Repository gelöscht",
    "change.repository.check.failed": "Repository-Prüfung fehlgeschlagen",
    "change.folder.created": "Ordner angelegt",
    "change.folder.updated": "Ordner geändert",
    "change.folder.deleted": "Ordner gelöscht",
    "change.document.created": "Dokument angelegt",
    "change.document.updated": "Dokument geändert",
    "change.document.deleted": "Dokument gelöscht",
    "change.document.contentUpdated": "Neuer Inhalt hochgeladen",
    "change.document.checkedOut": "Dokument ausgecheckt",
    "change.document.checkedIn": "Dokument eingecheckt",
    "change.document.checkOutCancelled": "Auschecken abgebrochen",
    "change.document.activated": "Dokument freigegeben",
    "change.document.obsoleted": "Dokument obsolet",
    "change.document.archived": "Dokument archiviert",
    "change.document.restored": "Dokument wiederhergestellt",
    "change.permission.created": "Berechtigung erteilt",
    "change.permission.updated": "Berechtigung geändert",
    "change.permission.deleted": "Berechtigung entzogen",
    "enum.active": "aktiv",
    "enum.inactive": "inaktiv",
    "enum.maintenance": "Wartung",
    "enum.draft": "Entwurf",
    "enum.obsolete": "obsolet",
    "enum.archived": "archiviert",
    "enum.suspended": "gesperrt",
    "quota.repositories": "Repositorys",
    "quota.documents": "Dokumente",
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
/// problem of a repository check), rendered later in the reader's language.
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
  assert(renderMessage("fr", "error.notFound", ["@term.document", "ZX"]) == "Document 'ZX' not found");
  assert(renderMessage("de", "error.notFound", ["@term.folder", "j1"]) == "Ordner 'j1' wurde nicht gefunden");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  auto stored = encodeMessage("check.noAddress", "SharePoint");
  assert(decodeMessage("en", stored) == "Repository 'SharePoint' has no CMIS address" && decodeMessage("de", stored) == "Das Repository 'SharePoint' hat keine CMIS-Adresse");
  assert(decodeMessage("de", "plain text") == "plain text" && decodeMessage("en", "") == "");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
