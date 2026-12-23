/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Texts of the web console (tabler.io) in English and German. Business
/// messages (errors, rules, diagnostics) come from the domain catalog.
module uim.platform.analytics.presentation.web.i18n;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

// initialized at compile time: no module constructor (the domain message
// catalog has one, and both import the package — a constructor cycle)
private immutable string[string] webEnglish = [
    // app
    "app.name": "Analytics",
    "app.console": "Console",
    // nav
    "nav.main": "Overview",
    "nav.dashboard": "Dashboard",
    "nav.files": "File storage",
    "nav.access": "Access management",
    "nav.users": "Users",
    "nav.roles": "Roles",
    "nav.rights": "Rights matrix",
    "nav.fiori": "Fiori app",
    "nav.collapse": "Collapse sidebar",
    "nav.expand": "Expand sidebar",
    "nav.panel": "Context panel",
    "nav.audit": "Audit log",
    // session
    "session.language": "Language",
    "session.logout": "Sign out",
    "session.signedInAs": "Signed in as",
    "session.tenant": "Tenant",
    "session.mode": "Security",
    "session.openMode": "Open mode: no login, every right granted (local development only)",
    "session.ended": "Your session has ended. Please sign in again.",
    // login
    "login.title": "Sign in to your account",
    "login.user": "User name",
    "login.password": "Password",
    "login.tenant": "Tenant",
    "login.submit": "Sign in",
    "login.loggedOut": "You have been signed out",
    // panel
    "panel.title": "Context",
    "panel.you": "You",
    "panel.scopes": "Your rights",
    "panel.roles": "Your roles",
    "panel.notifications": "Notifications",
    "panel.noNotifications": "No notifications",
    "panel.help": "Help",
    // help
    "help.users": "Users of the built-in login. Their rights are the union of the rights of their roles. Changes apply to their next page view.",
    "help.roles": "A role is a named set of rights. Built-in roles cannot be deleted; the Administrator keeps every right.",
    "help.rights": "Click a cell to grant or revoke a right of a role. Revoking a right also revokes the rights that imply it.",
    "help.audit": "Who changed what, sign-ins and refused calls, newest first. Entries are removed after the retention period.",
    // common
    "common.all": "All",
    "common.back": "Back",
    "common.builtIn": "built-in",
    "common.cancel": "Close",
    "common.changedAt": "Changed",
    "common.confirmDelete": "Really delete?",
    "common.create": "Create",
    "common.createdBy": "Created by",
    "common.delete": "Delete",
    "common.deleted": "Deleted",
    "common.description": "Description",
    "common.edit": "Edit",
    "common.empty": "Nothing here yet",
    "common.forbidden": "You do not have the right to open this page.",
    "common.id": "Id",
    "common.name": "Name",
    "common.none": "– none –",
    "common.save": "Save",
    "common.saved": "Saved",
    "common.search": "Search …",
    "common.size": "Size",
    "common.status": "Status",
    "common.confirm": "Are you sure?",
    "common.more": "Showing the {0} newest of {1} entries",
    // dashboard
    "dashboard.seed": "Load demo content",
    // kpi
    "kpi.files": "Stored files",
    "kpi.storage": "File storage used",
    "kpi.users": "Users",
    "kpi.roles": "Roles",
    // files
    "files.upload": "Upload a file",
    "files.file": "File",
    "files.folder": "Folder",
    "files.folderHint": "e.g. schemas/orders",
    "files.root": "All files",
    "files.usage": "{0} files · {1}",
    "files.uploadedBy": "Uploaded by",
    "files.uploadedAt": "Uploaded",
    "files.download": "Download",
    "files.stored": "'{0}' was stored",
    // users
    "users.user": "User",
    "users.new": "New user",
    "users.edit": "Edit user",
    "users.displayName": "Display name",
    "users.email": "E-mail",
    "users.language": "Language",
    "users.password": "Password",
    "users.passwordHint": "leave empty to keep the password",
    "users.roles": "Roles",
    "users.effective": "Effective rights",
    "users.lastLogin": "Last sign-in",
    "users.locked": "locked",
    "users.unlock": "Unlock",
    // roles
    "roles.new": "New role",
    "roles.edit": "Edit role",
    "roles.scopes": "Rights",
    "roles.users": "Users",
    // rights
    "rights.role": "Role",
    "rights.legend": "Rights",
    // scope
    "scope.Admin": "Users, roles, rights, the audit log and the tenants",
    // lang
    "lang.en": "English",
    "lang.de": "Deutsch",
    // audit
    "audit.when": "Time",
    "audit.actor": "User",
    "audit.event": "Event",
    "audit.message": "Message",
    // category
    "category.security": "Sign-in",
    "category.administration": "Administration",
    "category.configuration": "Configuration",
    "category.content": "Content",
    "category.system": "System",
    // severity
    "severity.info": "Info",
    "severity.warning": "Warning",
    "severity.error": "Error",
    // priority
    // ── analytics ───────────────────────────────────────────────────────
    "nav.content": "Analytics",
    "nav.connections": "Connections",
    "nav.assets": "Stories & dashboards",
    "help.dashboard": "Key figures of this tenant: data connections, assets by status and kind, and the file storage.",
    "help.files": "Data uploads (CSV, Excel), documentation and exports of the tenant, optionally assigned to an asset.",
    "help.connections": "Data connections reach the source systems (SAP Datasphere, SAP HANA, SAP S/4HANA, SAP BW, OData, SQL) or uploaded files. “Check” verifies the configuration; connections that assets use cannot be deleted.",
    "help.assets": "Stories, dashboards, models, planning views and datasets. Drafts and private assets are only visible to their creator. Publishing needs at least one measure and an active connection.",
    "common.asset": "Asset",
    "common.connection": "Connection",
    "dashboard.seeded": "Demo content loaded: {0} connections, {1} assets ({2} published)",
    "dashboard.emptyTenant": "This tenant has no content yet. Create connections and assets in the Fiori app or over the API, or load the demo content.",
    "dashboard.recent": "Recently changed assets",
    "dashboard.connectionQuota": "Connections of the plan",
    "dashboard.assetQuota": "Assets of the plan",
    "kpi.connections": "Connections active",
    "kpi.failedConnections": "Failing connections",
    "kpi.published": "Published assets",
    "kpi.drafts": "Drafts",
    "kpi.stories": "Stories",
    "kpi.dashboards": "Dashboards",
    "kpi.models": "Models",
    "kpi.publications24h": "Publications (24 h)",
    "scope.Read": "Read connections, published assets, files, key figures and notifications",
    "scope.Publish": "Publish and unpublish assets (includes Read)",
    "scope.Manage": "Maintain connections and assets, check connections, upload files, demo content (includes Publish)",
    "connections.type": "Type",
    "connections.mode": "Mode",
    "connections.source": "Source system",
    "connections.assets": "Assets",
    "connections.lastCheck": "Last check",
    "connections.check": "Check",
    "connections.checked": "Check passed: {0}",
    "assets.kind": "Kind",
    "assets.folder": "Folder",
    "assets.version": "Version",
    "assets.measures": "Measures",
    "assets.publishedAt": "Published",
    "assets.publish": "Publish",
    "assets.unpublish": "Unpublish",
    "assets.archive": "Archive",
    "assets.restore": "Restore",
    "kind.story": "Story",
    "kind.dashboard": "Dashboard",
    "kind.model": "Model",
    "kind.planning": "Planning",
    "kind.dataset": "Dataset",
    // built-in roles (shown while their description is unchanged)
    "role.Viewer.description": "Read published assets, the connections and the KPIs",
    "role.Publisher.description": "Publish and unpublish assets",
    "role.Modeler.description": "Create and change data connections, stories, dashboards, models and planning views",
    "role.Administrator.description": "Everything, including users, roles, the audit log and the tenants",
    // audit messages: {0} object, {1} subject, {2} action
    "audit.pattern": "{0} {1} {2}",
    "audit.subject": "'{0}'",
    "audit.changed": "changed: {0}",
    "audit.object.asset": "Asset",
    "audit.object.connection": "Connection",
    "audit.object.file": "File",
    "audit.object.housekeeping": "Housekeeping",
    "audit.object.log": "Audit log",
    "audit.object.login": "Login",
    "audit.object.password": "Password",
    "audit.object.role": "Role",
    "audit.object.service": "Service",
    "audit.object.task": "Task",
    "audit.object.tenant": "Tenant",
    "audit.object.token": "Token",
    "audit.object.user": "User",
    "audit.object.version": "Version",
    "audit.action.activated": "activated",
    "audit.action.archived": "archived",
    "audit.action.cancelled": "cancelled",
    "audit.action.changed": "changed",
    "audit.action.check.failed": "check failed",
    "audit.action.checked": "checked",
    "audit.action.created": "created",
    "audit.action.deleted": "deleted",
    "audit.action.done": "done",
    "audit.action.downloaded": "downloaded",
    "audit.action.failed": "failed",
    "audit.action.issued": "issued",
    "audit.action.locked": "locked",
    "audit.action.offboarded": "offboarded",
    "audit.action.profileUpdated": "profile updated",
    "audit.action.published": "published",
    "audit.action.purged": "purged",
    "audit.action.restored": "restored",
    "audit.action.resumed": "resumed",
    "audit.action.started": "started",
    "audit.action.succeeded": "succeeded",
    "audit.action.suspended": "suspended",
    "audit.action.unlocked": "unlocked",
    "audit.action.unpublished": "unpublished",
    "audit.action.updated": "updated",
    "audit.action.uploaded": "uploaded",
  ];

private immutable string[string] webGerman = [
    // app
    "app.name": "Analytics",
    "app.console": "Konsole",
    // nav
    "nav.main": "Übersicht",
    "nav.dashboard": "Dashboard",
    "nav.files": "Dateiablage",
    "nav.access": "Zugriffsverwaltung",
    "nav.users": "Benutzer",
    "nav.roles": "Rollen",
    "nav.rights": "Rechtematrix",
    "nav.fiori": "Fiori-App",
    "nav.collapse": "Seitenleiste einklappen",
    "nav.expand": "Seitenleiste ausklappen",
    "nav.panel": "Kontextleiste",
    "nav.audit": "Audit-Log",
    // session
    "session.language": "Sprache",
    "session.logout": "Abmelden",
    "session.signedInAs": "Angemeldet als",
    "session.tenant": "Mandant",
    "session.mode": "Sicherheit",
    "session.openMode": "Offener Modus: keine Anmeldung, alle Rechte (nur für die lokale Entwicklung)",
    "session.ended": "Ihre Sitzung ist beendet. Bitte melden Sie sich erneut an.",
    // login
    "login.title": "Bei Ihrem Konto anmelden",
    "login.user": "Benutzername",
    "login.password": "Kennwort",
    "login.tenant": "Mandant",
    "login.submit": "Anmelden",
    "login.loggedOut": "Sie wurden abgemeldet",
    // panel
    "panel.title": "Kontext",
    "panel.you": "Sie",
    "panel.scopes": "Ihre Rechte",
    "panel.roles": "Ihre Rollen",
    "panel.notifications": "Benachrichtigungen",
    "panel.noNotifications": "Keine Benachrichtigungen",
    "panel.help": "Hilfe",
    // help
    "help.users": "Benutzer der eingebauten Anmeldung. Ihre Rechte sind die Vereinigung der Rechte ihrer Rollen. Änderungen wirken ab dem nächsten Seitenaufruf.",
    "help.roles": "Eine Rolle ist eine benannte Menge von Rechten. Eingebaute Rollen sind nicht löschbar; der Administrator behält alle Rechte.",
    "help.rights": "Klicken Sie auf eine Zelle, um einer Rolle ein Recht zu erteilen oder zu entziehen. Mit einem Recht werden auch die Rechte entzogen, die es einschließen.",
    "help.audit": "Wer was geändert hat, Anmeldungen und abgewiesene Aufrufe, die neuesten zuerst. Einträge werden nach der Aufbewahrungsfrist entfernt.",
    // common
    "common.all": "Alle",
    "common.back": "Zurück",
    "common.builtIn": "eingebaut",
    "common.cancel": "Schließen",
    "common.changedAt": "Geändert",
    "common.confirmDelete": "Wirklich löschen?",
    "common.create": "Anlegen",
    "common.createdBy": "Angelegt von",
    "common.delete": "Löschen",
    "common.deleted": "Gelöscht",
    "common.description": "Beschreibung",
    "common.edit": "Bearbeiten",
    "common.empty": "Noch keine Einträge",
    "common.forbidden": "Ihnen fehlt das Recht, diese Seite zu öffnen.",
    "common.id": "ID",
    "common.name": "Name",
    "common.none": "– keine –",
    "common.save": "Sichern",
    "common.saved": "Gesichert",
    "common.search": "Suchen …",
    "common.size": "Größe",
    "common.status": "Status",
    "common.confirm": "Sind Sie sicher?",
    "common.more": "Die {0} neuesten von {1} Einträgen",
    // dashboard
    "dashboard.seed": "Demo-Inhalte laden",
    // kpi
    "kpi.files": "Gespeicherte Dateien",
    "kpi.storage": "Belegte Dateiablage",
    "kpi.users": "Benutzer",
    "kpi.roles": "Rollen",
    // files
    "files.upload": "Datei hochladen",
    "files.file": "Datei",
    "files.folder": "Ordner",
    "files.folderHint": "z. B. schemas/orders",
    "files.root": "Alle Dateien",
    "files.usage": "{0} Dateien · {1}",
    "files.uploadedBy": "Hochgeladen von",
    "files.uploadedAt": "Hochgeladen",
    "files.download": "Herunterladen",
    "files.stored": "'{0}' wurde gespeichert",
    // users
    "users.user": "Benutzer",
    "users.new": "Neuer Benutzer",
    "users.edit": "Benutzer bearbeiten",
    "users.displayName": "Anzeigename",
    "users.email": "E-Mail",
    "users.language": "Sprache",
    "users.password": "Kennwort",
    "users.passwordHint": "leer lassen, um das Kennwort zu behalten",
    "users.roles": "Rollen",
    "users.effective": "Wirksame Rechte",
    "users.lastLogin": "Letzte Anmeldung",
    "users.locked": "gesperrt",
    "users.unlock": "Entsperren",
    // roles
    "roles.new": "Neue Rolle",
    "roles.edit": "Rolle bearbeiten",
    "roles.scopes": "Rechte",
    "roles.users": "Benutzer",
    // rights
    "rights.role": "Rolle",
    "rights.legend": "Rechte",
    // scope
    "scope.Admin": "Benutzer, Rollen, Rechte, das Audit-Log und die Mandanten",
    // lang
    "lang.en": "English",
    "lang.de": "Deutsch",
    // audit
    "audit.when": "Zeitpunkt",
    "audit.actor": "Benutzer",
    "audit.event": "Ereignis",
    "audit.message": "Meldung",
    // category
    "category.security": "Anmeldung",
    "category.administration": "Administration",
    "category.configuration": "Konfiguration",
    "category.content": "Inhalte",
    "category.system": "System",
    // severity
    "severity.info": "Info",
    "severity.warning": "Warnung",
    "severity.error": "Fehler",
    // priority
    // ── analytics ───────────────────────────────────────────────────────
    "nav.content": "Analytics",
    "nav.connections": "Verbindungen",
    "nav.assets": "Storys & Dashboards",
    "help.dashboard": "Kennzahlen dieses Mandanten: Datenverbindungen, Assets nach Status und Art sowie die Dateiablage.",
    "help.files": "Daten-Uploads (CSV, Excel), Dokumentation und Exporte des Mandanten, optional einem Asset zugeordnet.",
    "help.connections": "Datenverbindungen erreichen die Quellsysteme (SAP Datasphere, SAP HANA, SAP S/4HANA, SAP BW, OData, SQL) oder hochgeladene Dateien. „Prüfen“ kontrolliert die Konfiguration; Verbindungen, die Assets verwenden, können nicht gelöscht werden.",
    "help.assets": "Storys, Dashboards, Modelle, Planungssichten und Datensätze. Entwürfe und private Assets sieht nur ihr Ersteller. Zum Veröffentlichen braucht es mindestens eine Kennzahl und eine aktive Verbindung.",
    "common.asset": "Asset",
    "common.connection": "Verbindung",
    "dashboard.seeded": "Demo-Inhalte geladen: {0} Verbindungen, {1} Assets ({2} veröffentlicht)",
    "dashboard.emptyTenant": "Dieser Mandant hat noch keine Inhalte. Legen Sie Verbindungen und Assets in der Fiori-App oder über die API an, oder laden Sie die Demo-Inhalte.",
    "dashboard.recent": "Zuletzt geänderte Assets",
    "dashboard.connectionQuota": "Verbindungen des Plans",
    "dashboard.assetQuota": "Assets des Plans",
    "kpi.connections": "Verbindungen aktiv",
    "kpi.failedConnections": "Fehlerhafte Verbindungen",
    "kpi.published": "Veröffentlichte Assets",
    "kpi.drafts": "Entwürfe",
    "kpi.stories": "Storys",
    "kpi.dashboards": "Dashboards",
    "kpi.models": "Modelle",
    "kpi.publications24h": "Veröffentlichungen (24 h)",
    "scope.Read": "Verbindungen, veröffentlichte Assets, Dateien, Kennzahlen und Benachrichtigungen lesen",
    "scope.Publish": "Assets veröffentlichen und zurücknehmen (schließt Lesen ein)",
    "scope.Manage": "Verbindungen und Assets pflegen, Verbindungen prüfen, Dateien hochladen, Demo-Inhalte (schließt Veröffentlichen ein)",
    "connections.type": "Typ",
    "connections.mode": "Modus",
    "connections.source": "Quellsystem",
    "connections.assets": "Assets",
    "connections.lastCheck": "Letzte Prüfung",
    "connections.check": "Prüfen",
    "connections.checked": "Prüfung bestanden: {0}",
    "assets.kind": "Art",
    "assets.folder": "Ordner",
    "assets.version": "Version",
    "assets.measures": "Kennzahlen",
    "assets.publishedAt": "Veröffentlicht",
    "assets.publish": "Veröffentlichen",
    "assets.unpublish": "Zurücknehmen",
    "assets.archive": "Archivieren",
    "assets.restore": "Wiederherstellen",
    "kind.story": "Story",
    "kind.dashboard": "Dashboard",
    "kind.model": "Modell",
    "kind.planning": "Planung",
    "kind.dataset": "Datensatz",
    // eingebaute Rollen (solange ihre Beschreibung unverändert ist)
    "role.Viewer.description": "Veröffentlichte Assets, die Verbindungen und die Kennzahlen lesen",
    "role.Publisher.description": "Assets veröffentlichen und zurücknehmen",
    "role.Modeler.description": "Datenverbindungen, Storys, Dashboards, Modelle und Planungssichten anlegen und ändern",
    "role.Administrator.description": "Alles, einschließlich Benutzer, Rollen, Audit-Log und Mandanten",
    // Audit-Meldungen: {0} Objekt, {1} Gegenstand, {2} Aktion
    "audit.pattern": "{0} {1} {2}",
    "audit.subject": "„{0}“",
    "audit.changed": "geändert: {0}",
    "audit.object.asset": "Asset",
    "audit.object.connection": "Verbindung",
    "audit.object.file": "Datei",
    "audit.object.housekeeping": "Aufräumlauf",
    "audit.object.log": "Audit-Log",
    "audit.object.login": "Anmeldung",
    "audit.object.password": "Passwort",
    "audit.object.role": "Rolle",
    "audit.object.service": "Dienst",
    "audit.object.task": "Aufgabe",
    "audit.object.tenant": "Mandant",
    "audit.object.token": "Token",
    "audit.object.user": "Benutzer",
    "audit.object.version": "Version",
    "audit.action.activated": "aktiviert",
    "audit.action.archived": "archiviert",
    "audit.action.cancelled": "abgebrochen",
    "audit.action.changed": "geändert",
    "audit.action.check.failed": "Prüfung fehlgeschlagen",
    "audit.action.checked": "geprüft",
    "audit.action.created": "angelegt",
    "audit.action.deleted": "gelöscht",
    "audit.action.done": "abgeschlossen",
    "audit.action.downloaded": "heruntergeladen",
    "audit.action.failed": "fehlgeschlagen",
    "audit.action.issued": "ausgestellt",
    "audit.action.locked": "gesperrt",
    "audit.action.offboarded": "abgemeldet",
    "audit.action.profileUpdated": "Profil aktualisiert",
    "audit.action.published": "veröffentlicht",
    "audit.action.purged": "bereinigt",
    "audit.action.restored": "wiederhergestellt",
    "audit.action.resumed": "fortgesetzt",
    "audit.action.started": "gestartet",
    "audit.action.succeeded": "erfolgreich",
    "audit.action.suspended": "ausgesetzt",
    "audit.action.unlocked": "entsperrt",
    "audit.action.unpublished": "zurückgenommen",
    "audit.action.updated": "aktualisiert",
    "audit.action.uploaded": "hochgeladen",
  ];

/// The console text of a key ("de" or English; the key if unknown).
string webText(string language, string key) @trusted {
  if (language == "de")
    if (auto t = key in webGerman)
      return *t;
  if (auto t = key in webEnglish)
    return *t;
  return key;
}

/// The console text with "{0}", "{1}", … replaced.
string webText(string language, string key, const string[] args) {
  auto text = webText(language, key);
  foreach (i, a; args)
    text = text.replace("{" ~ i.to!string ~ "}", a);
  return text;
}

/// Keys of a language (tests: both are complete).
string[] webTextKeys(string language) @trusted {
  return (language == "de" ? webGerman.keys : webEnglish.keys).dup.sort.array;
}

///
unittest {
  assert(webTextKeys("en") == webTextKeys("de"), "the German console texts must have every English key");
  assert(webText("de", "nav.files") == "Dateiablage" && webText("fr", "nav.files") == "File storage");
  assert(webText("en", "files.stored", ["a.json"]) == "'a.json' was stored");
  foreach (s; knownScopes)
    assert(webText("de", "scope." ~ s) != "scope." ~ s);
  foreach (c; domainEnumValues!LogCategory)
    assert(webText("de", "category." ~ c) != "category." ~ c, c);
  foreach (s; domainEnumValues!LogSeverity)
    assert(webText("de", "severity." ~ s) != "severity." ~ s, s);
  foreach (k; domainEnumValues!AssetKind)
    assert(webText("de", "kind." ~ k) != "kind." ~ k, k);
}
