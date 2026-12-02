/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.team" or "@field.name") and are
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
    // ── term ──────────────────────────────────────────────────────────────
    "term.category": "Team category",
    "term.teamType": "Team type",
    "term.team": "Team",
    "term.member": "Team member",
    "term.function": "Member function",
    "term.context": "Responsibility context",
    "term.rule": "Responsibility rule",
    "term.definition": "Responsibility definition",
    "term.determinationLog": "Determination log",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── field ─────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.agents": "Agents",
    "field.attributes": "Attributes",
    "field.callerApp": "Calling application",
    "field.categoryId": "Team category",
    "field.code": "Code",
    "field.contextId": "Context",
    "field.date": "Date",
    "field.description": "Description",
    "field.details": "Details",
    "field.displayName": "Display name",
    "field.email": "E-mail",
    "field.eventType": "Event type",
    "field.expression": "Expression",
    "field.functionId": "Function",
    "field.functionIds": "Functions",
    "field.language": "Language",
    "field.message": "Message",
    "field.name": "Name",
    "field.namespace": "Namespace",
    "field.objectId": "Object ID",
    "field.objectType": "Object type",
    "field.parentTeamId": "Parent team",
    "field.password": "Password",
    "field.priority": "Priority",
    "field.role": "RACI role",
    "field.roleId": "Role",
    "field.roles": "RACI roles",
    "field.ruleId": "Rule",
    "field.ruleType": "Rule type",
    "field.scope": "Scope",
    "field.scopeValue": "Scope value",
    "field.status": "Status",
    "field.subject": "Subject",
    "field.teamId": "Team",
    "field.teamTypeId": "Team type",
    "field.tenant": "Tenant",
    "field.userId": "User",
    "field.userName": "User name",
    "field.validFrom": "Valid from",
    "field.validTo": "Valid to",
    "field.value": "Value",
    // ── error ─────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' not found",
    "error.exists": "{0} '{1}' already exists",
    "error.required": "{0} is required",
    "error.tooLong": "{0} must not be longer than {1} characters",
    "error.tooMany": "{0}: at most {1} entries",
    "error.range": "{0} must be between {1} and {2}",
    "error.invalidId": "{0} '{1}' is invalid (1-64 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidValue": "Invalid value for {0}: '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or timestamp",
    "error.invalidCode": "{0} '{1}' is invalid (1-16 characters: upper case letters, digits, '_', '-'; starting with a letter)",
    "error.invalidObjectType": "{0} '{1}' is invalid (dot separated names such as sap.mm.PurchaseOrder)",
    "error.invalidUser": "{0} '{1}' is not a valid user (1-256 characters without blanks, commas or semicolons)",
    "error.invalidEmail": "E-mail address '{0}' is invalid",
    "error.invalidAttributes": "{0} must be a flat JSON object with texts, numbers or booleans",
    "error.invalidExpression": "The expression is invalid at position {0}: {1}",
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
    // ── expr ──────────────────────────────────────────────────────────────
    "expr.empty": "the expression is empty",
    "expr.attribute": "an attribute name is expected",
    "expr.operator": "a comparison is expected (==, !=, <, <=, >, >=, in, contains, startsWith)",
    "expr.value": "a quoted text, a number, true or false is expected",
    "expr.list": "a list such as ('1000', '2000') is expected after 'in'",
    "expr.connector": "'and' or 'or' is expected",
    "expr.quote": "a quote is not closed",
    // ── rule ──────────────────────────────────────────────────────────────
    "rule.codeExists": "{0} with the code '{1}' already exists",
    "rule.categoryInUse": "Team category '{0}' is still used by {1} team types and teams",
    "rule.teamTypeInUse": "Team type '{0}' is still used by {1} teams",
    "rule.teamInUse": "Team '{0}' is still used by {1} rules and definitions",
    "rule.teamHasChildren": "Team '{0}' still has {1} sub-teams",
    "rule.teamCycle": "Team '{0}' cannot be placed below '{1}': the hierarchy would contain a cycle",
    "rule.teamArchived": "Team '{0}' is archived",
    "rule.functionInUse": "Function '{0}' is still used by {1} members, rules or definitions",
    "rule.functionInactive": "Function '{0}' is inactive",
    "rule.memberExists": "'{0}' is already {1} in team '{2}'",
    "rule.validityRange": "The validity cannot end ({1}) before it starts ({0})",
    "rule.contextInUse": "Context '{0}' still has {1} rules and definitions",
    "rule.objectTypeExists": "A context for the object type '{0}' already exists",
    "rule.ruleInUse": "Rule '{0}' is still used by {1} definitions",
    "rule.ruleNeedsAgents": "A direct assignment needs at least one agent",
    "rule.ruleNeedsTeam": "A rule of type '{0}' needs a team",
    "rule.ruleNeedsExpression": "A business rule needs an expression",
    "rule.otherContext": "Rule '{0}' belongs to context '{1}'",
    "rule.definitionTarget": "A definition needs a rule or a team",
    "rule.scopeValue": "A {0} scope needs a scope value",
    "rule.contextInactive": "Context '{0}' is inactive",
    "rule.objectTypeMismatch": "Context '{0}' is for '{1}', not for '{2}'",
    "rule.noContext": "There is no active context for the object type '{0}'",
    "rule.contextOrType": "A context or an object type is required",
    "rule.seedNotEmpty": "Tenant '{0}' already has teams or contexts: demo content needs an empty tenant",
    "rule.lockSelf": "You cannot lock your own account",
    "rule.deleteSelf": "You cannot delete your own account",
    "rule.lastAdmin": "The last administrator cannot be removed, locked or lose the Admin scope",
    "rule.adminRoleScopes": "The scopes of the built-in Administrator role cannot be changed",
    "rule.builtInRole": "The built-in role '{0}' cannot be deleted",
    "rule.roleInUse": "Role '{0}' is still assigned to {1} users",
    "rule.noAdminLeft": "Without the Admin scope of role '{0}' no administrator would remain",
    // ── det ───────────────────────────────────────────────────────────────
    "det.found": "{0} agents determined by rule '{1}'",
    "det.foundTeam": "{0} agents determined from team '{1}'",
    "det.noRules": "Context '{0}' has no active rules or definitions for this object",
    "det.noAgents": "No responsible agent found ({0} rules evaluated)",
    // ── auth ──────────────────────────────────────────────────────────────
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
    // ── term ──────────────────────────────────────────────────────────────
    "term.category": "Teamkategorie",
    "term.teamType": "Teamtyp",
    "term.team": "Team",
    "term.member": "Teammitglied",
    "term.function": "Mitgliedsfunktion",
    "term.context": "Zuständigkeitskontext",
    "term.rule": "Zuständigkeitsregel",
    "term.definition": "Zuständigkeitsdefinition",
    "term.determinationLog": "Ermittlungsprotokoll",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    // ── field ─────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.agents": "Bearbeiter",
    "field.attributes": "Attribute",
    "field.callerApp": "Aufrufende Anwendung",
    "field.categoryId": "Teamkategorie",
    "field.code": "Kürzel",
    "field.contextId": "Kontext",
    "field.date": "Datum",
    "field.description": "Beschreibung",
    "field.details": "Details",
    "field.displayName": "Anzeigename",
    "field.email": "E-Mail",
    "field.eventType": "Ereignisart",
    "field.expression": "Ausdruck",
    "field.functionId": "Funktion",
    "field.functionIds": "Funktionen",
    "field.language": "Sprache",
    "field.message": "Meldung",
    "field.name": "Name",
    "field.namespace": "Namensraum",
    "field.objectId": "Objekt-ID",
    "field.objectType": "Objekttyp",
    "field.parentTeamId": "Übergeordnetes Team",
    "field.password": "Kennwort",
    "field.priority": "Priorität",
    "field.role": "RACI-Rolle",
    "field.roleId": "Rolle",
    "field.roles": "RACI-Rollen",
    "field.ruleId": "Regel",
    "field.ruleType": "Regeltyp",
    "field.scope": "Geltungsbereich",
    "field.scopeValue": "Wert des Geltungsbereichs",
    "field.status": "Status",
    "field.subject": "Objekt",
    "field.teamId": "Team",
    "field.teamTypeId": "Teamtyp",
    "field.tenant": "Mandant",
    "field.userId": "Benutzer",
    "field.userName": "Benutzername",
    "field.validFrom": "Gültig ab",
    "field.validTo": "Gültig bis",
    "field.value": "Wert",
    // ── error ─────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' wurde nicht gefunden",
    "error.exists": "{0} '{1}' existiert bereits",
    "error.required": "{0} ist erforderlich",
    "error.tooLong": "{0} darf höchstens {1} Zeichen lang sein",
    "error.tooMany": "{0}: höchstens {1} Einträge",
    "error.range": "{0} muss zwischen {1} und {2} liegen",
    "error.invalidId": "{0} '{1}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
    "error.invalidCode": "{0} '{1}' ist ungültig (1-16 Zeichen: Großbuchstaben, Ziffern, '_', '-'; beginnend mit Buchstabe)",
    "error.invalidObjectType": "{0} '{1}' ist ungültig (durch Punkte getrennte Namen wie sap.mm.PurchaseOrder)",
    "error.invalidUser": "{0} '{1}' ist kein gültiger Benutzer (1-256 Zeichen ohne Leerzeichen, Kommas oder Semikolons)",
    "error.invalidEmail": "E-Mail-Adresse '{0}' ist ungültig",
    "error.invalidAttributes": "{0} muss ein flaches JSON-Objekt mit Texten, Zahlen oder Wahrheitswerten sein",
    "error.invalidExpression": "Der Ausdruck ist an Position {0} ungültig: {1}",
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
    // ── expr ──────────────────────────────────────────────────────────────
    "expr.empty": "der Ausdruck ist leer",
    "expr.attribute": "ein Attributname wird erwartet",
    "expr.operator": "ein Vergleich wird erwartet (==, !=, <, <=, >, >=, in, contains, startsWith)",
    "expr.value": "ein Text in Anführungszeichen, eine Zahl, true oder false wird erwartet",
    "expr.list": "nach 'in' wird eine Liste wie ('1000', '2000') erwartet",
    "expr.connector": "'and' oder 'or' wird erwartet",
    "expr.quote": "ein Anführungszeichen ist nicht geschlossen",
    // ── rule ──────────────────────────────────────────────────────────────
    "rule.codeExists": "{0} mit dem Kürzel '{1}' existiert bereits",
    "rule.categoryInUse": "Teamkategorie '{0}' wird noch von {1} Teamtypen und Teams verwendet",
    "rule.teamTypeInUse": "Teamtyp '{0}' wird noch von {1} Teams verwendet",
    "rule.teamInUse": "Team '{0}' wird noch von {1} Regeln und Definitionen verwendet",
    "rule.teamHasChildren": "Team '{0}' hat noch {1} Unterteams",
    "rule.teamCycle": "Team '{0}' kann nicht unter '{1}' eingeordnet werden: die Hierarchie enthielte einen Zyklus",
    "rule.teamArchived": "Team '{0}' ist archiviert",
    "rule.functionInUse": "Funktion '{0}' wird noch von {1} Mitgliedern, Regeln oder Definitionen verwendet",
    "rule.functionInactive": "Funktion '{0}' ist inaktiv",
    "rule.memberExists": "'{0}' ist bereits {1} im Team '{2}'",
    "rule.validityRange": "Die Gültigkeit kann nicht enden ({1}), bevor sie beginnt ({0})",
    "rule.contextInUse": "Kontext '{0}' hat noch {1} Regeln und Definitionen",
    "rule.objectTypeExists": "Ein Kontext für den Objekttyp '{0}' existiert bereits",
    "rule.ruleInUse": "Regel '{0}' wird noch von {1} Definitionen verwendet",
    "rule.ruleNeedsAgents": "Eine direkte Zuordnung benötigt mindestens einen Bearbeiter",
    "rule.ruleNeedsTeam": "Eine Regel vom Typ '{0}' benötigt ein Team",
    "rule.ruleNeedsExpression": "Eine Geschäftsregel benötigt einen Ausdruck",
    "rule.otherContext": "Regel '{0}' gehört zum Kontext '{1}'",
    "rule.definitionTarget": "Eine Definition benötigt eine Regel oder ein Team",
    "rule.scopeValue": "Ein Geltungsbereich '{0}' benötigt einen Wert",
    "rule.contextInactive": "Kontext '{0}' ist inaktiv",
    "rule.objectTypeMismatch": "Kontext '{0}' gilt für '{1}', nicht für '{2}'",
    "rule.noContext": "Es gibt keinen aktiven Kontext für den Objekttyp '{0}'",
    "rule.contextOrType": "Ein Kontext oder ein Objekttyp ist erforderlich",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Teams oder Kontexte: Demo-Inhalte benötigen einen leeren Mandanten",
    "rule.lockSelf": "Sie können Ihr eigenes Konto nicht sperren",
    "rule.deleteSelf": "Sie können Ihr eigenes Konto nicht löschen",
    "rule.lastAdmin": "Der letzte Administrator kann nicht entfernt, gesperrt oder um den Admin-Scope gebracht werden",
    "rule.adminRoleScopes": "Die Scopes der eingebauten Rolle Administrator können nicht geändert werden",
    "rule.builtInRole": "Die eingebaute Rolle '{0}' kann nicht gelöscht werden",
    "rule.roleInUse": "Rolle '{0}' ist noch {1} Benutzern zugeordnet",
    "rule.noAdminLeft": "Ohne den Admin-Scope der Rolle '{0}' bliebe kein Administrator übrig",
    // ── det ───────────────────────────────────────────────────────────────
    "det.found": "{0} Bearbeiter durch Regel '{1}' ermittelt",
    "det.foundTeam": "{0} Bearbeiter aus Team '{1}' ermittelt",
    "det.noRules": "Kontext '{0}' hat keine aktiven Regeln oder Definitionen für dieses Objekt",
    "det.noAgents": "Kein zuständiger Bearbeiter gefunden ({0} Regeln ausgewertet)",
    // ── auth ──────────────────────────────────────────────────────────────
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
  assert(renderMessage("fr", "error.notFound", ["@term.rule", "r1"]) == "Responsibility rule 'r1' not found");
  assert(renderMessage("de", "error.notFound", ["@term.context", "po"]) == "Zuständigkeitskontext 'po' wurde nicht gefunden");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
