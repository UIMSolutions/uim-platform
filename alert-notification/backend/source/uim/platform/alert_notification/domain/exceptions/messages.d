/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Message catalog of the business messages in English and German.
///
/// A message is a key plus arguments; "{0}", "{1}", … in the template are
/// replaced by the arguments. Arguments starting with "@" are catalog keys
/// themselves (terms such as "@term.instance" or "@field.name") and are
/// translated too. Unknown languages fall back to English, unknown keys to
/// the key itself.
module uim.platform.alert_notification.domain.exceptions.messages;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    // ── term ─────────────────────────────────────────────────────────────────────
    "term.condition": "Condition",
    "term.action": "Action",
    "term.subscription": "Subscription",
    "term.event": "Event",
    "term.delivery": "Delivery",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── field ────────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.actionId": "Action",
    "field.actionIds": "Actions",
    "field.body": "Body",
    "field.category": "Category",
    "field.conditionId": "Condition",
    "field.conditionIds": "Conditions",
    "field.date": "Date",
    "field.deliveryId": "Delivery",
    "field.description": "Description",
    "field.destination": "Destination",
    "field.details": "Details",
    "field.displayName": "Display name",
    "field.email": "E-mail",
    "field.eventId": "Event",
    "field.eventTimestamp": "Event time",
    "field.eventType": "Event type",
    "field.fallbackActionId": "Fallback action",
    "field.labels": "Labels",
    "field.language": "Language",
    "field.mandatory": "Mandatory",
    "field.message": "Message",
    "field.name": "Name",
    "field.password": "Password",
    "field.predicate": "Predicate",
    "field.propertyKey": "Property",
    "field.propertyValue": "Value",
    "field.region": "Region",
    "field.resourceInstance": "Resource instance",
    "field.resourceName": "Resource name",
    "field.resourceType": "Resource type",
    "field.roleId": "Role",
    "field.scopes": "Scopes",
    "field.severity": "Severity",
    "field.snoozedUntil": "Snoozed until",
    "field.state": "State",
    "field.status": "Status",
    "field.subject": "Subject",
    "field.subscriptionId": "Subscription",
    "field.tagKey": "Tag",
    "field.tags": "Tags",
    "field.tenant": "Tenant",
    "field.type": "Type",
    "field.userId": "User",
    "field.userName": "User name",
    "field.value": "Value",
    // ── error ────────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' not found",
    "error.exists": "{0} '{1}' already exists",
    "error.required": "{0} is required",
    "error.tooLong": "{0} must not be longer than {1} characters",
    "error.range": "{0} must be between {1} and {2}",
    "error.invalidId": "{0} '{1}' is invalid (1-64 characters: letters, digits, '.', '_', '-'; starting with a letter or digit)",
    "error.invalidValue": "Invalid value for {0}: '{1}' (allowed: {2})",
    "error.invalidDate": "{0} '{1}' is not an ISO 8601 date (YYYY-MM-DD) or timestamp",
    "error.invalidEventType": "Event type '{0}' is invalid (1-128 characters: letters, digits, '.', '_', ':', '-')",
    "error.invalidRegion": "Region '{0}' is invalid (2-32 characters: lower case letters, digits, '-')",
    "error.invalidTag": "Tag '{0}' is invalid (key=value; the key has 1-64 letters, digits, '.', '_', '-')",
    "error.invalidTagKey": "Tag key '{0}' is invalid (1-64 characters: letters, digits, '.', '_', '-')",
    "error.tooManyTags": "An event has at most {0} tags",
    "error.tooManyLabels": "At most {0} labels are allowed",
    "error.tooManyItems": "A subscription has at most {0} conditions and {0} actions",
    "error.tooManyRecipients": "An action has at most {0} recipients",
    "error.tagKeyOnlyForTags": "A tag key is only allowed for the property 'tag'",
    "error.invalidEmail": "E-mail address '{0}' is invalid",
    "error.invalidUrl": "'{0}' is not an http(s) URL",
    "error.storeNoDestination": "A store action has no destination",
    "error.subscriptionConditions": "A subscription needs at least one condition",
    "error.subscriptionActions": "A subscription needs at least one action",
    "error.eventTimeFuture": "The event time must not be more than one hour in the future",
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
    // ── rule ─────────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} with the name '{1}' already exists",
    "rule.transition": "{0} '{1}' cannot change from '{2}' to '{3}'",
    "rule.conditionInUse": "Condition '{0}' is used by {1} subscriptions",
    "rule.actionInUse": "Action '{0}' is used by {1} subscriptions",
    "rule.actionIsFallback": "Action '{0}' is the fallback of action '{1}'",
    "rule.fallbackSelf": "An action cannot be its own fallback",
    "rule.fallbackChain": "Action '{0}' has a fallback itself: fallbacks are one level deep",
    "rule.actionDisabled": "Action '{0}' is disabled",
    "rule.snoozeRange": "A snooze ends in the future and lasts at most 30 days",
    "rule.eventImmutable": "Events cannot be changed after they were sent",
    "rule.deliveryNotFailed": "Delivery '{0}' is {1}: only failed deliveries can be retried",
    "rule.seedNotEmpty": "Tenant '{0}' already has conditions, actions or subscriptions: demo content needs an empty tenant",
    "rule.lockSelf": "You cannot lock your own account",
    "rule.deleteSelf": "You cannot delete your own account",
    "rule.lastAdmin": "The last administrator cannot be removed, locked or lose the Admin scope",
    "rule.adminRoleScopes": "The scopes of the built-in Administrator role cannot be changed",
    "rule.builtInRole": "The built-in role '{0}' cannot be deleted",
    "rule.roleInUse": "Role '{0}' is still assigned to {1} users",
    "rule.noAdminLeft": "Without the Admin scope of role '{0}' no administrator would remain",
    // ── auth ─────────────────────────────────────────────────────────────────────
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
    // ── term ─────────────────────────────────────────────────────────────────────
    "term.condition": "Bedingung",
    "term.action": "Aktion",
    "term.subscription": "Abonnement",
    "term.event": "Ereignis",
    "term.delivery": "Zustellung",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    // ── field ────────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.actionId": "Aktion",
    "field.actionIds": "Aktionen",
    "field.body": "Text",
    "field.category": "Kategorie",
    "field.conditionId": "Bedingung",
    "field.conditionIds": "Bedingungen",
    "field.date": "Datum",
    "field.deliveryId": "Zustellung",
    "field.description": "Beschreibung",
    "field.destination": "Ziel",
    "field.details": "Details",
    "field.displayName": "Anzeigename",
    "field.email": "E-Mail",
    "field.eventId": "Ereignis",
    "field.eventTimestamp": "Ereigniszeit",
    "field.eventType": "Ereignistyp",
    "field.fallbackActionId": "Ersatzaktion",
    "field.labels": "Labels",
    "field.language": "Sprache",
    "field.mandatory": "Pflicht",
    "field.message": "Meldung",
    "field.name": "Name",
    "field.password": "Kennwort",
    "field.predicate": "Vergleich",
    "field.propertyKey": "Eigenschaft",
    "field.propertyValue": "Wert",
    "field.region": "Region",
    "field.resourceInstance": "Ressourceninstanz",
    "field.resourceName": "Ressourcenname",
    "field.resourceType": "Ressourcentyp",
    "field.roleId": "Rolle",
    "field.scopes": "Scopes",
    "field.severity": "Schweregrad",
    "field.snoozedUntil": "Pausiert bis",
    "field.state": "Zustand",
    "field.status": "Status",
    "field.subject": "Betreff",
    "field.subscriptionId": "Abonnement",
    "field.tagKey": "Tag",
    "field.tags": "Tags",
    "field.tenant": "Mandant",
    "field.type": "Typ",
    "field.userId": "Benutzer",
    "field.userName": "Benutzername",
    "field.value": "Wert",
    // ── error ────────────────────────────────────────────────────────────────────
    "error.notFound": "{0} '{1}' wurde nicht gefunden",
    "error.exists": "{0} '{1}' existiert bereits",
    "error.required": "{0} ist erforderlich",
    "error.tooLong": "{0} darf höchstens {1} Zeichen lang sein",
    "error.range": "{0} muss zwischen {1} und {2} liegen",
    "error.invalidId": "{0} '{1}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-'; beginnend mit Buchstabe oder Ziffer)",
    "error.invalidValue": "Ungültiger Wert für {0}: '{1}' (erlaubt: {2})",
    "error.invalidDate": "{0} '{1}' ist kein ISO-8601-Datum (JJJJ-MM-TT) oder Zeitstempel",
    "error.invalidEventType": "Ereignistyp '{0}' ist ungültig (1-128 Zeichen: Buchstaben, Ziffern, '.', '_', ':', '-')",
    "error.invalidRegion": "Region '{0}' ist ungültig (2-32 Zeichen: Kleinbuchstaben, Ziffern, '-')",
    "error.invalidTag": "Tag '{0}' ist ungültig (Schlüssel=Wert; der Schlüssel hat 1-64 Buchstaben, Ziffern, '.', '_', '-')",
    "error.invalidTagKey": "Tag-Schlüssel '{0}' ist ungültig (1-64 Zeichen: Buchstaben, Ziffern, '.', '_', '-')",
    "error.tooManyTags": "Ein Ereignis hat höchstens {0} Tags",
    "error.tooManyLabels": "Höchstens {0} Labels sind erlaubt",
    "error.tooManyItems": "Ein Abonnement hat höchstens {0} Bedingungen und {0} Aktionen",
    "error.tooManyRecipients": "Eine Aktion hat höchstens {0} Empfänger",
    "error.tagKeyOnlyForTags": "Ein Tag-Schlüssel ist nur für die Eigenschaft 'tag' erlaubt",
    "error.invalidEmail": "E-Mail-Adresse '{0}' ist ungültig",
    "error.invalidUrl": "'{0}' ist keine http(s)-URL",
    "error.storeNoDestination": "Eine Speicher-Aktion hat kein Ziel",
    "error.subscriptionConditions": "Ein Abonnement benötigt mindestens eine Bedingung",
    "error.subscriptionActions": "Ein Abonnement benötigt mindestens eine Aktion",
    "error.eventTimeFuture": "Die Ereigniszeit darf höchstens eine Stunde in der Zukunft liegen",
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
    // ── rule ─────────────────────────────────────────────────────────────────────
    "rule.nameExists": "{0} mit dem Namen '{1}' existiert bereits",
    "rule.transition": "{0} '{1}' kann nicht von '{2}' nach '{3}' wechseln",
    "rule.conditionInUse": "Bedingung '{0}' wird von {1} Abonnements verwendet",
    "rule.actionInUse": "Aktion '{0}' wird von {1} Abonnements verwendet",
    "rule.actionIsFallback": "Aktion '{0}' ist die Ersatzaktion von Aktion '{1}'",
    "rule.fallbackSelf": "Eine Aktion kann nicht ihre eigene Ersatzaktion sein",
    "rule.fallbackChain": "Aktion '{0}' hat selbst eine Ersatzaktion: Ersatzaktionen sind eine Ebene tief",
    "rule.actionDisabled": "Aktion '{0}' ist ausgeschaltet",
    "rule.snoozeRange": "Eine Pause endet in der Zukunft und dauert höchstens 30 Tage",
    "rule.eventImmutable": "Ereignisse können nach dem Senden nicht geändert werden",
    "rule.deliveryNotFailed": "Zustellung '{0}' ist {1}: nur fehlgeschlagene Zustellungen können wiederholt werden",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Bedingungen, Aktionen oder Abonnements: Demo-Inhalte benötigen einen leeren Mandanten",
    "rule.lockSelf": "Sie können Ihr eigenes Konto nicht sperren",
    "rule.deleteSelf": "Sie können Ihr eigenes Konto nicht löschen",
    "rule.lastAdmin": "Der letzte Administrator kann nicht entfernt, gesperrt oder um den Admin-Scope gebracht werden",
    "rule.adminRoleScopes": "Die Scopes der eingebauten Rolle Administrator können nicht geändert werden",
    "rule.builtInRole": "Die eingebaute Rolle '{0}' kann nicht gelöscht werden",
    "rule.roleInUse": "Rolle '{0}' ist noch {1} Benutzern zugeordnet",
    "rule.noAdminLeft": "Ohne den Admin-Scope der Rolle '{0}' bliebe kein Administrator übrig",
    // ── auth ─────────────────────────────────────────────────────────────────────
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
  assert(renderMessage("fr", "error.notFound", ["@term.subscription", "s1"]) == "Subscription 's1' not found");
  assert(renderMessage("de", "error.notFound", ["@term.delivery", "d1"]) == "Zustellung 'd1' wurde nicht gefunden");
  assert(renderMessage("de", "rule.transition", ["@term.delivery", "d1", "delivered", "pending"])
      == "Zustellung 'd1' kann nicht von 'delivered' nach 'pending' wechseln");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
