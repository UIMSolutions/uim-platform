/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.program" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.abap_compiler.domain.exceptions.messages;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    // ── term ────────────────────────────────────────────────────────────────────
    "term.program": "Program",
    "term.job": "Compilation job",
    "term.tenant": "Tenant",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── field ───────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.adminPassword": "Administrator password",
    "field.adminUser": "Administrator",
    "field.checkOnly": "Syntax check only",
    "field.contactEmail": "Contact e-mail",
    "field.date": "Date",
    "field.description": "Description",
    "field.details": "Details",
    "field.displayName": "Display name",
    "field.email": "E-mail",
    "field.eventType": "Event",
    "field.language": "Language",
    "field.maxCompilationsPerDay": "Max. compilations per day",
    "field.maxPrograms": "Max. programs",
    "field.maxUsers": "Max. users",
    "field.message": "Message",
    "field.name": "Name",
    "field.packageName": "Package",
    "field.password": "Password",
    "field.plan": "Plan",
    "field.programId": "Program",
    "field.programType": "Program type",
    "field.query": "Search term",
    "field.roleId": "Role",
    "field.scopes": "Scopes",
    "field.sourceCode": "Source code",
    "field.status": "Status",
    "field.subject": "Subject",
    "field.tenant": "Tenant",
    "field.title": "Title",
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
    "error.invalidProgramName": "Program name '{0}' is invalid (1-40 characters: letters, digits, '_' and a namespace such as /UIM/; starting with a letter or '/')",
    "error.invalidPackage": "Package '{0}' is invalid (1-30 characters: letters, digits, '_', '/', '$')",
    "error.invalidValue": "Invalid value for {0}: '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or timestamp",
    "error.invalidEmail": "E-mail address '{0}' is invalid",
    "error.immutable": "'{0}' of '{1}' cannot be changed",
    "error.unknownScope": "Unknown scope '{0}' (allowed: {1})",
    "error.missingScope": "Missing authorization (scope) '{0}'",
    "error.roleScopes": "A role needs at least one scope",
    "error.userRoles": "A user needs at least one role",
    "term.file": "File",
    "field.fileId": "File id",
    "field.fileName": "File name",
    "field.folder": "Folder",
    "error.invalidFileName": "'{0}' is not a valid file name",
    "error.invalidFolder": "'{0}' is not a valid folder",
    "error.fileEmpty": "The file is empty",
    "error.fileTooLarge": "The file has {0} bytes; at most {1} bytes are allowed",
    "rule.fileNotOwner": "Only the uploader or an administrator may delete '{0}'",
    "error.passwordLength": "The password must have at least {0} characters",
    "error.passwordDigits": "The password must not consist of digits only",
    "error.passwordLong": "The password is too long",
    "error.requestJson": "The request body is not valid JSON",
    "error.requestObject": "The request body must be a JSON object",
    "error.noSource": "Neither a program nor source code was given",
    // ── rule ────────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} with the name '{1}' already exists",
    "rule.programNameExists": "A program '{0}' already exists",
    "rule.quotaPrograms": "The plan of tenant '{0}' allows {1} programs",
    "rule.quotaCompilations": "The plan of tenant '{0}' allows {1} compilations per day",
    "rule.quotaUsers": "The plan of tenant '{0}' allows {1} users",
    "rule.providerOnly": "Tenants are managed in the provider tenant '{0}'",
    "rule.providerTenant": "The provider tenant '{0}' cannot be registered, suspended or offboarded",
    "rule.tenantSuspended": "Tenant '{0}' is suspended",
    "rule.seedNotEmpty": "Tenant '{0}' already has programs: demo content needs an empty tenant",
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
    // ── diagnostics of the compiler ─────────────────────────────────────────────
    "diag.L001": "Literal opened with {0} is not closed on this line",
    "diag.P001": "Statement '{0}' is not terminated by a period",
    "diag.P002": "Chained statement without operands after ':'",
    "diag.S001": "'{0}' without matching '{1}'",
    "diag.S002": "Block '{0}' is not closed: '{1}' is missing",
    "diag.S003": "'{0}' is already declared in this context",
    "diag.S004": "'{0}' is only allowed inside '{1}'",
    "diag.S005": "'{0}' does not introduce a program of type {1}",
    "diag.W001": "PERFORM (subroutine call) is obsolete in ABAP Objects: call a method instead",
    "diag.W002": "The program does not start with its introductory statement ({0})",
    "diag.W003": "Unknown statement '{0}'",
    "diag.I001": "'{0}' is obsolete: use the modern syntax (assignments, internal tables without header lines)",
    // ── notification ────────────────────────────────────────────────────────────
    "notification.compileFailed": "Program '{0}' does not compile",
    "notification.compileFailedText": "{1} errors in the compilation of {0}. Open the program and fix them.",
    "notification.notCompiled": "{0} programs changed since their last compilation",
    "notification.notCompiledText": "Compile them to see whether they are still free of errors.",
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
    "change.program.created": "Program created",
    "change.program.updated": "Program changed",
    "change.program.deleted": "Program deleted",
    "change.compile.succeeded": "Compiled",
    "change.compile.failed": "Compilation failed",
    // ── misc ────────────────────────────────────────────────────────────────────
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.programs": "programs",
    "quota.compilationsPerDay": "compilations per day",
    "quota.users": "users",
  ];

  german = [
    // ── term ────────────────────────────────────────────────────────────────────
    "term.program": "Programm",
    "term.job": "Übersetzungslauf",
    "term.tenant": "Mandant",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    // ── field ───────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.adminPassword": "Administrator-Kennwort",
    "field.adminUser": "Administrator",
    "field.checkOnly": "Nur Syntaxprüfung",
    "field.contactEmail": "Kontakt-E-Mail",
    "field.date": "Datum",
    "field.description": "Beschreibung",
    "field.details": "Details",
    "field.displayName": "Anzeigename",
    "field.email": "E-Mail",
    "field.eventType": "Ereignis",
    "field.language": "Sprache",
    "field.maxCompilationsPerDay": "Max. Übersetzungen pro Tag",
    "field.maxPrograms": "Max. Programme",
    "field.maxUsers": "Max. Benutzer",
    "field.message": "Nachricht",
    "field.name": "Name",
    "field.packageName": "Paket",
    "field.password": "Kennwort",
    "field.plan": "Plan",
    "field.programId": "Programm",
    "field.programType": "Programmtyp",
    "field.query": "Suchbegriff",
    "field.roleId": "Rolle",
    "field.scopes": "Scopes",
    "field.sourceCode": "Quelltext",
    "field.status": "Status",
    "field.subject": "Betreff",
    "field.tenant": "Mandant",
    "field.title": "Titel",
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
    "error.invalidProgramName": "Programmname '{0}' ist ungültig (1-40 Zeichen: Buchstaben, Ziffern, '_' und ein Namensraum wie /UIM/; beginnend mit Buchstabe oder '/')",
    "error.invalidPackage": "Paket '{0}' ist ungültig (1-30 Zeichen: Buchstaben, Ziffern, '_', '/', '$')",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
    "error.invalidEmail": "E-Mail-Adresse '{0}' ist ungültig",
    "error.immutable": "'{0}' von '{1}' kann nicht geändert werden",
    "error.unknownScope": "Unbekannter Scope '{0}' (erlaubt: {1})",
    "error.missingScope": "Fehlende Berechtigung (Scope) '{0}'",
    "error.roleScopes": "Eine Rolle benötigt mindestens einen Scope",
    "error.userRoles": "Ein Benutzer benötigt mindestens eine Rolle",
    "term.file": "Datei",
    "field.fileId": "Datei-ID",
    "field.fileName": "Dateiname",
    "field.folder": "Ordner",
    "error.invalidFileName": "'{0}' ist kein gültiger Dateiname",
    "error.invalidFolder": "'{0}' ist kein gültiger Ordner",
    "error.fileEmpty": "Die Datei ist leer",
    "error.fileTooLarge": "Die Datei hat {0} Bytes; erlaubt sind höchstens {1} Bytes",
    "rule.fileNotOwner": "Nur der Hochladende oder ein Administrator darf '{0}' löschen",
    "error.passwordLength": "Das Kennwort muss mindestens {0} Zeichen lang sein",
    "error.passwordDigits": "Das Kennwort darf nicht nur aus Ziffern bestehen",
    "error.passwordLong": "Das Kennwort ist zu lang",
    "error.requestJson": "Der Request-Body ist kein gültiges JSON",
    "error.requestObject": "Der Request-Body muss ein JSON-Objekt sein",
    "error.noSource": "Es wurde weder ein Programm noch Quelltext angegeben",
    // ── rule ────────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} mit dem Namen '{1}' existiert bereits",
    "rule.programNameExists": "Ein Programm '{0}' existiert bereits",
    "rule.quotaPrograms": "Der Plan des Mandanten '{0}' erlaubt {1} Programme",
    "rule.quotaCompilations": "Der Plan des Mandanten '{0}' erlaubt {1} Übersetzungen pro Tag",
    "rule.quotaUsers": "Der Plan des Mandanten '{0}' erlaubt {1} Benutzer",
    "rule.providerOnly": "Mandanten werden im Provider-Mandanten '{0}' verwaltet",
    "rule.providerTenant": "Der Provider-Mandant '{0}' kann nicht registriert, gesperrt oder entfernt werden",
    "rule.tenantSuspended": "Mandant '{0}' ist gesperrt",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Programme: Demo-Inhalte benötigen einen leeren Mandanten",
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
    // ── diagnostics of the compiler ─────────────────────────────────────────────
    "diag.L001": "Das mit {0} begonnene Literal wird in dieser Zeile nicht geschlossen",
    "diag.P001": "Die Anweisung '{0}' wird nicht durch einen Punkt abgeschlossen",
    "diag.P002": "Kettensatz ohne Operanden nach ':'",
    "diag.S001": "'{0}' ohne zugehöriges '{1}'",
    "diag.S002": "Der Block '{0}' wird nicht geschlossen: '{1}' fehlt",
    "diag.S003": "'{0}' ist in diesem Kontext bereits deklariert",
    "diag.S004": "'{0}' ist nur innerhalb von '{1}' erlaubt",
    "diag.S005": "'{0}' leitet kein Programm vom Typ {1} ein",
    "diag.W001": "PERFORM (Unterprogrammaufruf) ist in ABAP Objects obsolet: rufen Sie eine Methode auf",
    "diag.W002": "Das Programm beginnt nicht mit seiner einleitenden Anweisung ({0})",
    "diag.W003": "Unbekannte Anweisung '{0}'",
    "diag.I001": "'{0}' ist obsolet: verwenden Sie die moderne Syntax (Zuweisungen, interne Tabellen ohne Kopfzeile)",
    // ── notification ────────────────────────────────────────────────────────────
    "notification.compileFailed": "Programm '{0}' lässt sich nicht übersetzen",
    "notification.compileFailedText": "{1} Fehler bei der Übersetzung vom {0}. Öffnen Sie das Programm und beheben Sie sie.",
    "notification.notCompiled": "{0} Programme wurden seit ihrer letzten Übersetzung geändert",
    "notification.notCompiledText": "Übersetzen Sie sie, um zu prüfen, ob sie noch fehlerfrei sind.",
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
    "change.program.created": "Programm angelegt",
    "change.program.updated": "Programm geändert",
    "change.program.deleted": "Programm gelöscht",
    "change.compile.succeeded": "Übersetzt",
    "change.compile.failed": "Übersetzung fehlgeschlagen",
    // ── misc ────────────────────────────────────────────────────────────────────
    "plan.free": "Free",
    "plan.standard": "Standard",
    "plan.enterprise": "Enterprise",
    "quota.programs": "Programme",
    "quota.compilationsPerDay": "Übersetzungen pro Tag",
    "quota.users": "Benutzer",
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
/// diagnostic), rendered later in the reader's language.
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
  assert(renderMessage("fr", "error.notFound", ["@term.program", "ZX"]) == "Program 'ZX' not found");
  assert(renderMessage("de", "error.notFound", ["@term.job", "j1"]) == "Übersetzungslauf 'j1' wurde nicht gefunden");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  auto stored = encodeMessage("diag.S001", "ENDIF", "IF");
  assert(decodeMessage("en", stored) == "'ENDIF' without matching 'IF'" && decodeMessage("de", stored) == "'ENDIF' ohne zugehöriges 'IF'");
  assert(decodeMessage("de", "plain text") == "plain text" && decodeMessage("en", "") == "");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
