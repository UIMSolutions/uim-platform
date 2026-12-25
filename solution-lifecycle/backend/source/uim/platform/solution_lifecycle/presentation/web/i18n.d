/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Texts of the web console (tabler.io) in English and German. Business
/// messages (errors, rules) come from the domain catalog.
module uim.platform.solution_lifecycle.presentation.web.i18n;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

// initialized at compile time: no module constructor (the domain message
// catalog has one, and both import the package — a constructor cycle)
private immutable string[string] webEnglish = [
    // app
    "app.name": "Solution Lifecycle",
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
    "nav.lifecycle": "Lifecycle",
    "nav.solutions": "Solutions",
    "nav.archives": "Archives",
    "nav.operations": "Operations",
    "nav.subscriptions": "Subscriptions",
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
    "common.archive": "Archive",
    "common.version": "Version",
    "common.space": "Space",
    "common.modules": "Modules",
    "common.type": "Type",
    "common.namespace": "Namespace",
    "common.extension": "Extension descriptor (JSON, optional)",
    "common.details": "Details",
    // files
    "files.upload": "Upload a file",
    "files.file": "File",
    "files.folder": "Folder",
    "files.folderHint": "e.g. releases/shop",
    "files.root": "All files",
    "files.usage": "{0} files · {1}",
    "files.uploadedBy": "Uploaded by",
    "files.uploadedAt": "Uploaded",
    "files.download": "Download",
    "files.stored": "'{0}' was stored",
    "files.tooLarge": "The file is too large (at most {0})",
    "files.max": "At most {0}",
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
    "users.noLogin": "Users can only be created with the built-in login (authMode “jwt”).",
    // roles
    "roles.new": "New role",
    "roles.edit": "Edit role",
    "roles.scopes": "Rights",
    "roles.users": "Users",
    // rights
    "rights.role": "Role",
    "rights.legend": "Rights",
    // scope
    "scope.Read": "Read archives, solutions, operations, subscriptions, files, key figures and notifications",
    "scope.Admin": "Users, roles, rights, the audit log and the tenants",
    "scope.Manage": "Undeploy, unsubscribe, delete archives and any file, demo content, housekeeping (includes Deploy)",
    "scope.Deploy": "Register archives, deploy, update, subscribe, abort operations, upload files (includes Read)",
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
    "category.system": "System",
    "category.operation": "Operations",
    // severity
    "severity.info": "Info",
    "severity.warning": "Warning",
    "severity.error": "Error",
    // help
    "help.dashboard": "Key figures of this tenant: solutions, archives, operations, available updates and the file storage.",
    "help.archives": "An archive is one version of a multitarget application. With its deployment descriptor (mtad as JSON), ID, version and modules are read from it. Choose the .mtar to keep the file as well.",
    "help.archive": "Deploying creates a solution in a space. An archive that solutions or running operations use cannot be deleted. Its stored files are kept when it is deleted.",
    "help.solutions": "The applications running in the spaces of this tenant. The blue arrow marks solutions for which a newer archive is registered.",
    "help.solution": "Version and modules change only when an operation has finished. A failed update keeps the previous version. A solution other tenants subscribe to cannot be undeployed.",
    "help.operations": "Every deployment, update, removal and subscription runs as an operation. The list refreshes itself while operations are running.",
    "help.operation": "The service advances the operation by itself; “Next step” advances it at once. After an abort the target returns to its previous state.",
    "help.subscriptions": "Solutions of the type “provided” are offered to all other tenants. A subscription uses the solution of the provider.",
    "help.files": "Archive files (.mtar), descriptors and documents of the tenant. Uploads need the right Deploy; the uploader or a user with Manage may delete.",
    "help.users": "Users of the built-in login. Their rights are the union of the rights of their roles. Changes apply to their next page view.",
    "help.roles": "A role is a named set of rights. Built-in roles cannot be deleted; the Administrator keeps every right.",
    "help.rights": "Click a cell to grant or revoke a right of a role. Revoking a right also revokes the rights that imply it.",
    "help.audit": "Who changed what, sign-ins and refused calls, newest first. Entries are removed after the retention period.",
    // dashboard
    "dashboard.seed": "Load demo content",
    "dashboard.seeded": "Demo content loaded: {0} archives, {1} solutions, {2} operations",
    "dashboard.emptyTenant": "This tenant has no archives yet. Register one under “Archives”, or load the demo content.",
    "dashboard.recent": "Recent operations",
    "dashboard.updates": "Available updates",
    "dashboard.solutionQuota": "Solutions of the plan",
    "dashboard.subscriptionQuota": "Subscriptions of the plan",
    // kpi
    "kpi.solutions": "Solutions deployed",
    "kpi.archives": "Archives",
    "kpi.running": "Running operations",
    "kpi.failed": "Failed solutions",
    "kpi.updates": "Updates available",
    "kpi.subscriptions": "Active subscriptions",
    "kpi.success": "Successful operations",
    "kpi.files": "Stored files",
    "kpi.users": "Users",
    "kpi.roles": "Roles",
    // archives
    "archives.details": "Archive",
    "archives.new": "Register an archive",
    "archives.file": "Archive file (.mtar, optional)",
    "archives.fileHint": "Name, size and SHA-256 are taken from the file.",
    "archives.descriptor": "Deployment descriptor (mtad as JSON)",
    "archives.descriptorHint": "With a descriptor, ID and version may stay empty.",
    "archives.register": "Register",
    "archives.deploy": "Deploy",
    "archives.platforms": "Target platforms",
    "archives.checksum": "Checksum",
    "archives.validated": "descriptor checked",
    "archives.usedBy": "Used by solutions",
    "archives.files": "Stored files",
    "archives.stored": "File is stored",
    "archives.mtaId": "MTA ID",
    "archives.fileName": "File name",
    "archives.requires": "Resources",
    // solutions
    "solutions.details": "Solution",
    "solutions.update": "Update",
    "solutions.redeploy": "Deploy again",
    "solutions.updateTo": "Update to",
    "solutions.updateAvailable": "Update to {0} available",
    "solutions.undeploy": "Undeploy",
    "solutions.deployedAt": "Deployed",
    "solutions.subscribers": "Subscribed tenants",
    "solutions.noArchive": "No other archive of this application is registered.",
    "solutions.confirmUndeploy": "Really undeploy this solution?",
    "solutions.state": "State",
    "solutions.urls": "URLs",
    // type
    "type.standard": "standard",
    "type.provided": "provided",
    // operations
    "operations.details": "Operation",
    "operations.type": "Operation",
    "operations.application": "Application",
    "operations.progress": "Progress",
    "operations.startedAt": "Started",
    "operations.startedBy": "Started by",
    "operations.duration": "Duration",
    "operations.log": "Log",
    "operations.next": "Next step",
    "operations.abort": "Abort",
    "operations.confirmAbort": "Really abort this operation?",
    "operations.aborted": "The operation was aborted",
    "operations.started": "{0} of {1} started",
    // subscriptions
    "subscriptions.mine": "Own subscriptions",
    "subscriptions.offers": "Offered by other tenants",
    "subscriptions.provider": "Provider",
    "subscriptions.subscribe": "Subscribe",
    "subscriptions.unsubscribe": "Unsubscribe",
    "subscriptions.confirm": "Really end this subscription?",
    "subscriptions.since": "Since",
    // status
    "status.deploying": "deploying",
    "status.deployed": "deployed",
    "status.updating": "updating",
    "status.deleting": "undeploying",
    "status.failed": "failed",
    "status.started": "started",
    "status.stopped": "stopped",
    "status.starting": "starting",
    "status.stopping": "stopping",
    "status.unknown": "unknown",
    "status.queued": "queued",
    "status.running": "running",
    "status.finished": "finished",
    "status.aborted": "aborted",
    "status.subscribing": "subscribing",
    "status.subscribed": "subscribed",
    "status.unsubscribing": "unsubscribing",
  ];

private immutable string[string] webGerman = [
    // app
    "app.name": "Solution Lifecycle",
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
    "nav.lifecycle": "Lebenszyklus",
    "nav.solutions": "Lösungen",
    "nav.archives": "Archive",
    "nav.operations": "Vorgänge",
    "nav.subscriptions": "Abonnements",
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
    "common.archive": "Archiv",
    "common.version": "Version",
    "common.space": "Space",
    "common.modules": "Module",
    "common.type": "Typ",
    "common.namespace": "Namensraum",
    "common.extension": "Erweiterungsdeskriptor (JSON, optional)",
    "common.details": "Details",
    // files
    "files.upload": "Datei hochladen",
    "files.file": "Datei",
    "files.folder": "Ordner",
    "files.folderHint": "z. B. releases/shop",
    "files.root": "Alle Dateien",
    "files.usage": "{0} Dateien · {1}",
    "files.uploadedBy": "Hochgeladen von",
    "files.uploadedAt": "Hochgeladen",
    "files.download": "Herunterladen",
    "files.stored": "'{0}' wurde gespeichert",
    "files.tooLarge": "Die Datei ist zu groß (höchstens {0})",
    "files.max": "Höchstens {0}",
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
    "users.noLogin": "Benutzer lassen sich nur mit der eingebauten Anmeldung anlegen (authMode „jwt“).",
    // roles
    "roles.new": "Neue Rolle",
    "roles.edit": "Rolle bearbeiten",
    "roles.scopes": "Rechte",
    "roles.users": "Benutzer",
    // rights
    "rights.role": "Rolle",
    "rights.legend": "Rechte",
    // scope
    "scope.Read": "Archive, Lösungen, Vorgänge, Abonnements, Dateien, Kennzahlen und Benachrichtigungen lesen",
    "scope.Admin": "Benutzer, Rollen, Rechte, das Audit-Log und die Mandanten",
    "scope.Manage": "Lösungen entfernen, Abonnements kündigen, Archive und alle Dateien löschen, Demo-Inhalte, Aufräumen (schließt Deploy ein)",
    "scope.Deploy": "Archive registrieren, deployen, aktualisieren, abonnieren, Vorgänge abbrechen, Dateien hochladen (schließt Read ein)",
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
    "category.system": "System",
    "category.operation": "Vorgänge",
    // severity
    "severity.info": "Info",
    "severity.warning": "Warnung",
    "severity.error": "Fehler",
    // help
    "help.dashboard": "Kennzahlen dieses Mandanten: Lösungen, Archive, Vorgänge, verfügbare Aktualisierungen und die Dateiablage.",
    "help.archives": "Ein Archiv ist eine Version einer Multitarget-Anwendung. Mit dem Deployment-Deskriptor (mtad als JSON) werden ID, Version und Module daraus gelesen. Wählen Sie die .mtar-Datei, um auch die Datei abzulegen.",
    "help.archive": "Das Deployment erzeugt eine Lösung in einem Space. Ein Archiv, das Lösungen oder laufende Vorgänge verwenden, kann nicht gelöscht werden. Abgelegte Dateien bleiben beim Löschen des Archivs erhalten.",
    "help.solutions": "Die Anwendungen in den Spaces dieses Mandanten. Der blaue Pfeil kennzeichnet Lösungen, für die ein neueres Archiv registriert ist.",
    "help.solution": "Version und Module ändern sich erst, wenn ein Vorgang abgeschlossen ist. Bei einer fehlgeschlagenen Aktualisierung bleibt die vorherige Version. Eine von anderen Mandanten abonnierte Lösung kann nicht entfernt werden.",
    "help.operations": "Jedes Deployment, jede Aktualisierung, Entfernung und jedes Abonnement läuft als Vorgang. Die Liste aktualisiert sich, solange Vorgänge laufen.",
    "help.operation": "Der Dienst führt den Vorgang selbst fort; „Nächster Schritt“ führt ihn sofort weiter. Nach einem Abbruch erhält das Ziel seinen vorherigen Zustand zurück.",
    "help.subscriptions": "Lösungen vom Typ „bereitgestellt“ werden allen anderen Mandanten angeboten. Ein Abonnement nutzt die Lösung des Anbieters.",
    "help.files": "Archivdateien (.mtar), Deskriptoren und Dokumente des Mandanten. Hochladen erfordert das Recht Deploy; löschen dürfen der Hochladende und Benutzer mit Manage.",
    "help.users": "Benutzer der eingebauten Anmeldung. Ihre Rechte sind die Vereinigung der Rechte ihrer Rollen. Änderungen wirken ab dem nächsten Seitenaufruf.",
    "help.roles": "Eine Rolle ist eine benannte Menge von Rechten. Eingebaute Rollen sind nicht löschbar; der Administrator behält alle Rechte.",
    "help.rights": "Klicken Sie auf eine Zelle, um einer Rolle ein Recht zu erteilen oder zu entziehen. Mit einem Recht werden auch die Rechte entzogen, die es einschließen.",
    "help.audit": "Wer was geändert hat, Anmeldungen und abgewiesene Aufrufe, die neuesten zuerst. Einträge werden nach der Aufbewahrungsfrist entfernt.",
    // dashboard
    "dashboard.seed": "Demo-Inhalte laden",
    "dashboard.seeded": "Demo-Inhalte geladen: {0} Archive, {1} Lösungen, {2} Vorgänge",
    "dashboard.emptyTenant": "Dieser Mandant hat noch keine Archive. Registrieren Sie eines unter „Archive“ oder laden Sie die Demo-Inhalte.",
    "dashboard.recent": "Letzte Vorgänge",
    "dashboard.updates": "Verfügbare Aktualisierungen",
    "dashboard.solutionQuota": "Lösungen des Tarifs",
    "dashboard.subscriptionQuota": "Abonnements des Tarifs",
    // kpi
    "kpi.solutions": "Lösungen deployt",
    "kpi.archives": "Archive",
    "kpi.running": "Laufende Vorgänge",
    "kpi.failed": "Fehlgeschlagene Lösungen",
    "kpi.updates": "Aktualisierungen verfügbar",
    "kpi.subscriptions": "Aktive Abonnements",
    "kpi.success": "Erfolgreiche Vorgänge",
    "kpi.files": "Gespeicherte Dateien",
    "kpi.users": "Benutzer",
    "kpi.roles": "Rollen",
    // archives
    "archives.details": "Archiv",
    "archives.new": "Archiv registrieren",
    "archives.file": "Archivdatei (.mtar, optional)",
    "archives.fileHint": "Name, Größe und SHA-256 werden aus der Datei übernommen.",
    "archives.descriptor": "Deployment-Deskriptor (mtad als JSON)",
    "archives.descriptorHint": "Mit Deskriptor dürfen ID und Version leer bleiben.",
    "archives.register": "Registrieren",
    "archives.deploy": "Deployen",
    "archives.platforms": "Zielplattformen",
    "archives.checksum": "Prüfsumme",
    "archives.validated": "Deskriptor geprüft",
    "archives.usedBy": "Verwendet von Lösungen",
    "archives.files": "Abgelegte Dateien",
    "archives.stored": "Datei ist abgelegt",
    "archives.mtaId": "MTA-ID",
    "archives.fileName": "Dateiname",
    "archives.requires": "Ressourcen",
    // solutions
    "solutions.details": "Lösung",
    "solutions.update": "Aktualisieren",
    "solutions.redeploy": "Erneut deployen",
    "solutions.updateTo": "Aktualisieren auf",
    "solutions.updateAvailable": "Aktualisierung auf {0} verfügbar",
    "solutions.undeploy": "Entfernen",
    "solutions.deployedAt": "Deployt",
    "solutions.subscribers": "Abonnierende Mandanten",
    "solutions.noArchive": "Von dieser Anwendung ist kein weiteres Archiv registriert.",
    "solutions.confirmUndeploy": "Diese Lösung wirklich entfernen?",
    "solutions.state": "Zustand",
    "solutions.urls": "URLs",
    // type
    "type.standard": "Standard",
    "type.provided": "bereitgestellt",
    // operations
    "operations.details": "Vorgang",
    "operations.type": "Vorgang",
    "operations.application": "Anwendung",
    "operations.progress": "Fortschritt",
    "operations.startedAt": "Gestartet",
    "operations.startedBy": "Gestartet von",
    "operations.duration": "Dauer",
    "operations.log": "Protokoll",
    "operations.next": "Nächster Schritt",
    "operations.abort": "Abbrechen",
    "operations.confirmAbort": "Diesen Vorgang wirklich abbrechen?",
    "operations.aborted": "Der Vorgang wurde abgebrochen",
    "operations.started": "{0} von {1} gestartet",
    // subscriptions
    "subscriptions.mine": "Eigene Abonnements",
    "subscriptions.offers": "Von anderen Mandanten angeboten",
    "subscriptions.provider": "Anbieter",
    "subscriptions.subscribe": "Abonnieren",
    "subscriptions.unsubscribe": "Kündigen",
    "subscriptions.confirm": "Dieses Abonnement wirklich kündigen?",
    "subscriptions.since": "Seit",
    // status
    "status.deploying": "wird deployt",
    "status.deployed": "deployt",
    "status.updating": "wird aktualisiert",
    "status.deleting": "wird entfernt",
    "status.failed": "fehlgeschlagen",
    "status.started": "gestartet",
    "status.stopped": "gestoppt",
    "status.starting": "startet",
    "status.stopping": "stoppt",
    "status.unknown": "unbekannt",
    "status.queued": "wartend",
    "status.running": "läuft",
    "status.finished": "abgeschlossen",
    "status.aborted": "abgebrochen",
    "status.subscribing": "wird abonniert",
    "status.subscribed": "abonniert",
    "status.unsubscribing": "wird gekündigt",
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
  assert(webText("en", "files.stored", ["a.mtar"]) == "'a.mtar' was stored");
  foreach (s; knownScopes)
    assert(webText("de", "scope." ~ s) != "scope." ~ s);
  foreach (c; domainEnumValues!LogCategory)
    assert(webText("de", "category." ~ c) != "category." ~ c, c);
  foreach (s; domainEnumValues!LogSeverity)
    assert(webText("de", "severity." ~ s) != "severity." ~ s, s);
  void complete(E)() {
    foreach (v; domainEnumValues!E)
      assert(webText("de", "status." ~ v) != "status." ~ v, v);
  }

  complete!MtaStatus();
  complete!ModuleState();
  complete!OperationStatus();
  complete!SubscriptionStatus();
}
