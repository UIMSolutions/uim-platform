/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Texts of the web console (tabler.io) in English and German. Business
/// messages (errors, rules, diagnostics) come from the domain catalog.
module uim.platform.event_mesh.presentation.web.i18n;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

// initialized at compile time: no module constructor (the domain message
// catalog has one, and both import the package — a constructor cycle)
private immutable string[string] webEnglish = [
    // app
    "app.name": "Event Mesh",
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
    "nav.mesh": "Event mesh",
    "nav.brokers": "Brokers",
    "nav.queues": "Queues",
    "nav.topics": "Topics & subscriptions",
    "nav.messages": "Messages",
    "nav.publish": "Publish",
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
    "help.dashboard": "Key figures of the event mesh of this tenant: brokers, queues, messages and the file storage.",
    "help.files": "Schemas, AsyncAPI documents, sample payloads and documentation of the tenant. Uploads need the right Manage; the uploader or an administrator may delete.",
    "help.users": "Users of the built-in login. Their rights are the union of the rights of their roles. Changes apply to their next page view.",
    "help.roles": "A role is a named set of rights. Built-in roles cannot be deleted; the Administrator keeps every right.",
    "help.rights": "Click a cell to grant or revoke a right of a role. Revoking a right also revokes the rights that imply it.",
    "help.brokers": "The event brokers of the tenant and what they carry. Brokers are created and changed in the Fiori app or over the API.",
    "help.queues": "Fill level of every queue. “Receive” takes the next message (urgent first, then the oldest); acknowledge or reject it afterwards. Purging removes all open messages.",
    "help.topics": "Topics are the addresses messages are published to. Subscriptions select them with filters: * stands for one level, > for all further levels.",
    "help.messages": "One entry per copy of a message, newest first. Refused messages stay visible with their reason.",
    "help.message": "A delivered message is with its consumer: acknowledge it when it is processed, or reject it to return it to its queue.",
    "help.publish": "Publish to a topic, or directly to a queue. A topic with a schema checks its payloads.",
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
    "common.broker": "Broker",
    "common.more": "Showing the {0} newest of {1} entries",
    // dashboard
    "dashboard.seed": "Load demo content",
    "dashboard.seeded": "Demo content loaded: {0} brokers, {1} queues, {2} messages",
    "dashboard.emptyTenant": "This tenant has no brokers yet. Create one in the Fiori app or over the API, or load the demo content.",
    "dashboard.recent": "Recent messages",
    "dashboard.brokerQuota": "Brokers of the plan",
    "dashboard.queueQuota": "Queues of the plan",
    "dashboard.messageQuota": "Publications today",
    // kpi
    "kpi.files": "Stored files",
    "kpi.storage": "File storage used",
    "kpi.users": "Users",
    "kpi.roles": "Roles",
    "kpi.brokers": "Brokers running",
    "kpi.queues": "Queues",
    "kpi.topics": "Topics",
    "kpi.subscriptions": "Active subscriptions",
    "kpi.pending": "Pending messages",
    "kpi.delivered": "With a consumer",
    "kpi.deadLettered": "Dead-lettered",
    "kpi.rejected": "Rejected",
    "kpi.published24h": "Published (24 h)",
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
    "scope.Read": "Read the mesh, its messages, files, key figures and notifications",
    "scope.Admin": "Users, roles, rights, the audit log and the tenants",
    "scope.Publish": "Publish, receive, acknowledge and reject messages (includes Read)",
    "scope.Manage": "Maintain mesh objects, purge queues, upload files, demo content (includes Publish)",
    // lang
    "lang.en": "English",
    "lang.de": "Deutsch",
    // brokers
    "brokers.class": "Class",
    "brokers.region": "Region",
    "brokers.version": "Version",
    // queues
    "queues.fill": "Spool",
    "queues.depth": "Open messages",
    "queues.dead": "Dead message queue",
    "queues.purge": "Purge",
    "queues.purged": "{0} messages removed",
    "queues.receive": "Receive the next message",
    "queues.empty": "No message is waiting in this queue",
    // topics
    "topics.topics": "Topics",
    "topics.subscriptions": "Subscriptions",
    "topics.address": "Address",
    "topics.schema": "Schema",
    "topics.filter": "Filter",
    "topics.selector": "Selector",
    "topics.received": "Messages",
    // messages
    "messages.topic": "Topic",
    "messages.queue": "Queue",
    "messages.target": "Queue / subscription",
    "messages.priority": "Priority",
    "messages.payload": "Payload",
    "messages.contentType": "Content type",
    "messages.publishedAt": "Published",
    "messages.deliveredAt": "Delivered",
    "messages.acknowledgedAt": "Acknowledged",
    "messages.expiresAt": "Expires",
    "messages.redeliveries": "Redeliveries",
    "messages.correlation": "Correlation ID",
    "messages.reason": "Reason",
    "messages.details": "Message",
    "messages.acknowledge": "Acknowledge",
    "messages.reject": "Reject",
    "messages.truncated": "The payload is long; only the beginning is shown.",
    // publish
    "publish.toTopic": "Topic address",
    "publish.toQueue": "Or directly to a queue",
    "publish.ttl": "Time to live (seconds, 0 = no expiry)",
    "publish.done": "Published: {0} copies delivered, {1} rejected, {2} brokers reached",
    "publish.noTtl": "The time to live must be a whole number",
    // audit
    "audit.when": "Time",
    "audit.actor": "User",
    "audit.event": "Event",
    "audit.message": "Message",
    // category
    "category.security": "Sign-in",
    "category.administration": "Administration",
    "category.configuration": "Configuration",
    "category.messaging": "Messaging",
    "category.system": "System",
    // severity
    "severity.info": "Info",
    "severity.warning": "Warning",
    "severity.error": "Error",
    // priority
    "priority.low": "low",
    "priority.normal": "normal",
    "priority.high": "high",
    "priority.urgent": "urgent",
  ];

private immutable string[string] webGerman = [
    // app
    "app.name": "Event Mesh",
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
    "nav.mesh": "Event Mesh",
    "nav.brokers": "Broker",
    "nav.queues": "Queues",
    "nav.topics": "Topics & Subskriptionen",
    "nav.messages": "Nachrichten",
    "nav.publish": "Veröffentlichen",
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
    "help.dashboard": "Kennzahlen des Event Mesh dieses Mandanten: Broker, Queues, Nachrichten und die Dateiablage.",
    "help.files": "Schemas, AsyncAPI-Dokumente, Beispielnachrichten und Dokumentation des Mandanten. Hochladen erfordert das Recht Manage; löschen dürfen der Hochladende und Administratoren.",
    "help.users": "Benutzer der eingebauten Anmeldung. Ihre Rechte sind die Vereinigung der Rechte ihrer Rollen. Änderungen wirken ab dem nächsten Seitenaufruf.",
    "help.roles": "Eine Rolle ist eine benannte Menge von Rechten. Eingebaute Rollen sind nicht löschbar; der Administrator behält alle Rechte.",
    "help.rights": "Klicken Sie auf eine Zelle, um einer Rolle ein Recht zu erteilen oder zu entziehen. Mit einem Recht werden auch die Rechte entzogen, die es einschließen.",
    "help.brokers": "Die Event-Broker des Mandanten und ihre Inhalte. Angelegt und geändert werden Broker in der Fiori-App oder über die API.",
    "help.queues": "Füllstand aller Queues. „Empfangen“ holt die nächste Nachricht (dringende zuerst, dann die älteste); danach bestätigen oder ablehnen. Leeren entfernt alle offenen Nachrichten.",
    "help.topics": "Topics sind die Adressen, an die Nachrichten veröffentlicht werden. Subskriptionen wählen sie mit Filtern aus: * steht für eine Ebene, > für alle weiteren.",
    "help.messages": "Ein Eintrag je Kopie einer Nachricht, die neuesten zuerst. Abgelehnte Nachrichten bleiben mit ihrem Grund sichtbar.",
    "help.message": "Eine zugestellte Nachricht liegt beim Verbraucher: Bestätigen Sie sie nach der Verarbeitung oder lehnen Sie sie ab, dann geht sie zurück in ihre Queue.",
    "help.publish": "An ein Topic oder direkt an eine Queue veröffentlichen. Ein Topic mit Schema prüft seine Nutzdaten.",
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
    "common.broker": "Broker",
    "common.more": "Die {0} neuesten von {1} Einträgen",
    // dashboard
    "dashboard.seed": "Demo-Inhalte laden",
    "dashboard.seeded": "Demo-Inhalte geladen: {0} Broker, {1} Queues, {2} Nachrichten",
    "dashboard.emptyTenant": "Dieser Mandant hat noch keine Broker. Legen Sie einen in der Fiori-App oder über die API an, oder laden Sie die Demo-Inhalte.",
    "dashboard.recent": "Letzte Nachrichten",
    "dashboard.brokerQuota": "Broker des Tarifs",
    "dashboard.queueQuota": "Queues des Tarifs",
    "dashboard.messageQuota": "Veröffentlichungen heute",
    // kpi
    "kpi.files": "Gespeicherte Dateien",
    "kpi.storage": "Belegte Dateiablage",
    "kpi.users": "Benutzer",
    "kpi.roles": "Rollen",
    "kpi.brokers": "Broker in Betrieb",
    "kpi.queues": "Queues",
    "kpi.topics": "Topics",
    "kpi.subscriptions": "Aktive Subskriptionen",
    "kpi.pending": "Wartende Nachrichten",
    "kpi.delivered": "Beim Verbraucher",
    "kpi.deadLettered": "Unzustellbar",
    "kpi.rejected": "Abgelehnt",
    "kpi.published24h": "Veröffentlicht (24 h)",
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
    "scope.Read": "Das Mesh, seine Nachrichten, Dateien, Kennzahlen und Benachrichtigungen lesen",
    "scope.Admin": "Benutzer, Rollen, Rechte, das Audit-Log und die Mandanten",
    "scope.Publish": "Nachrichten veröffentlichen, empfangen, bestätigen und ablehnen (schließt Read ein)",
    "scope.Manage": "Mesh-Objekte pflegen, Queues leeren, Dateien hochladen, Demo-Inhalte (schließt Publish ein)",
    // lang
    "lang.en": "English",
    "lang.de": "Deutsch",
    // brokers
    "brokers.class": "Klasse",
    "brokers.region": "Region",
    "brokers.version": "Version",
    // queues
    "queues.fill": "Spool",
    "queues.depth": "Offene Nachrichten",
    "queues.dead": "Queue für Unzustellbares",
    "queues.purge": "Leeren",
    "queues.purged": "{0} Nachrichten entfernt",
    "queues.receive": "Nächste Nachricht empfangen",
    "queues.empty": "In dieser Queue wartet keine Nachricht",
    // topics
    "topics.topics": "Topics",
    "topics.subscriptions": "Subskriptionen",
    "topics.address": "Adresse",
    "topics.schema": "Schema",
    "topics.filter": "Filter",
    "topics.selector": "Selektor",
    "topics.received": "Nachrichten",
    // messages
    "messages.topic": "Topic",
    "messages.queue": "Queue",
    "messages.target": "Queue / Subskription",
    "messages.priority": "Priorität",
    "messages.payload": "Nutzdaten",
    "messages.contentType": "Inhaltstyp",
    "messages.publishedAt": "Veröffentlicht",
    "messages.deliveredAt": "Zugestellt",
    "messages.acknowledgedAt": "Bestätigt",
    "messages.expiresAt": "Läuft ab",
    "messages.redeliveries": "Neuzustellungen",
    "messages.correlation": "Korrelations-ID",
    "messages.reason": "Grund",
    "messages.details": "Nachricht",
    "messages.acknowledge": "Bestätigen",
    "messages.reject": "Ablehnen",
    "messages.truncated": "Die Nutzdaten sind lang; nur der Anfang wird angezeigt.",
    // publish
    "publish.toTopic": "Topic-Adresse",
    "publish.toQueue": "Oder direkt an eine Queue",
    "publish.ttl": "Lebensdauer (Sekunden, 0 = kein Ablauf)",
    "publish.done": "Veröffentlicht: {0} Kopien zugestellt, {1} abgelehnt, {2} Broker erreicht",
    "publish.noTtl": "Die Lebensdauer muss eine ganze Zahl sein",
    // audit
    "audit.when": "Zeitpunkt",
    "audit.actor": "Benutzer",
    "audit.event": "Ereignis",
    "audit.message": "Meldung",
    // category
    "category.security": "Anmeldung",
    "category.administration": "Administration",
    "category.configuration": "Konfiguration",
    "category.messaging": "Nachrichten",
    "category.system": "System",
    // severity
    "severity.info": "Info",
    "severity.warning": "Warnung",
    "severity.error": "Fehler",
    // priority
    "priority.low": "niedrig",
    "priority.normal": "normal",
    "priority.high": "hoch",
    "priority.urgent": "dringend",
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
  foreach (p; domainEnumValues!MessagePriority)
    assert(webText("de", "priority." ~ p) != "priority." ~ p, p);
}
