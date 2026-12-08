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
module uim.platform.logistic_management.domain.exceptions.messages;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

private immutable string[string] english;
private immutable string[string] german;

shared static this() {
  english = [
    // ── term ──────────────────────────────────────────────────────────────────
    "term.carrier": "Carrier",
    "term.location": "Location",
    "term.freightOrder": "Freight order",
    "term.shipment": "Shipment",
    "term.delivery": "Delivery",
    "term.deliveryItem": "Delivery item",
    "term.warehouseOrder": "Warehouse order",
    "term.warehouseTask": "Warehouse task",
    "term.role": "Role",
    "term.user": "User",
    "term.logEntry": "Log entry",
    "term.resource": "Resource",
    // ── field ─────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.actualArrival": "Actual arrival",
    "field.actualDate": "Actual date",
    "field.actualDeparture": "Actual departure",
    "field.assignedTo": "Assigned to",
    "field.carrierId": "Carrier",
    "field.city": "City",
    "field.code": "Code",
    "field.confirmedQuantity": "Confirmed quantity",
    "field.contactEmail": "Contact e-mail",
    "field.contactPhone": "Contact phone",
    "field.country": "Country",
    "field.date": "Date",
    "field.deliveryAddress": "Delivery address",
    "field.deliveryId": "Delivery",
    "field.description": "Description",
    "field.destinationBin": "Destination bin",
    "field.destinationLocationId": "Destination",
    "field.details": "Details",
    "field.direction": "Direction",
    "field.displayName": "Display name",
    "field.dueAt": "Due date",
    "field.email": "E-mail",
    "field.eventType": "Event type",
    "field.freightOrderId": "Freight order",
    "field.itemNumber": "Item number",
    "field.language": "Language",
    "field.locationId": "Location",
    "field.locationType": "Location type",
    "field.message": "Message",
    "field.name": "Name",
    "field.number": "Number",
    "field.originLocationId": "Origin",
    "field.partnerId": "Partner",
    "field.partnerName": "Partner name",
    "field.password": "Password",
    "field.plannedArrival": "Planned arrival",
    "field.plannedDate": "Planned date",
    "field.plannedDeparture": "Planned departure",
    "field.postalCode": "Postal code",
    "field.productDescription": "Product description",
    "field.productId": "Product",
    "field.quantity": "Quantity",
    "field.roleId": "Role",
    "field.shipmentId": "Shipment",
    "field.sourceBin": "Source bin",
    "field.status": "Status",
    "field.statusMessage": "Status message",
    "field.street": "Street",
    "field.subject": "Subject",
    "field.taskType": "Task type",
    "field.taxId": "Tax ID",
    "field.tenant": "Tenant",
    "field.trackingNumber": "Tracking number",
    "field.transportMode": "Transport mode",
    "field.transportModes": "Transport modes",
    "field.unit": "Unit",
    "field.userId": "User",
    "field.userName": "User name",
    "field.value": "Value",
    "field.volumeM3": "Volume (m³)",
    "field.warehouseOrderId": "Warehouse order",
    "field.weightKg": "Weight (kg)",
    // ── error ─────────────────────────────────────────────────────────────────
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
    "error.invalidNumber": "{0} '{1}' is invalid (1-32 characters: upper case letters, digits, '-', '_', '/')",
    "error.invalidBin": "{0} '{1}' is not a valid storage bin (1-32 characters: upper case letters, digits, '-', '_', '.')",
    "error.invalidUnit": "Unit '{0}' is invalid (1-8 upper case letters or digits, e.g. PC, KG, PAL)",
    "error.invalidProduct": "{0} '{1}' is invalid (1-40 characters without blanks, commas or semicolons)",
    "error.invalidCountry": "Country '{0}' is not an ISO country code (two upper case letters, e.g. DE)",
    "error.invalidPhone": "Phone number '{0}' is invalid",
    "error.invalidEmail": "E-mail address '{0}' is invalid",
    "error.positive": "{0} must be greater than zero",
    "error.notNegative": "{0} must not be negative",
    "error.tooLarge": "{0} is too large",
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
    // ── rule ──────────────────────────────────────────────────────────────────
    "rule.codeExists": "{0} with the code '{1}' already exists",
    "rule.numberExists": "{0} with the number '{1}' already exists",
    "rule.transition": "{0} '{1}' cannot change from '{2}' to '{3}'",
    "rule.notChangeable": "{0} '{1}' cannot be changed in status '{2}'",
    "rule.notDeletable": "{0} '{1}' cannot be deleted in status '{2}' (only new or cancelled documents)",
    "rule.carrierInUse": "Carrier '{0}' is still used by {1} freight orders",
    "rule.carrierInactive": "Carrier '{0}' is {1} and cannot take freight orders",
    "rule.carrierMode": "Carrier '{0}' does not offer the transport mode '{1}'",
    "rule.carrierModes": "A carrier needs at least one transport mode",
    "rule.locationInUse": "Location '{0}' is still used by {1} documents",
    "rule.locationInactive": "Location '{0}' is inactive",
    "rule.notWarehouse": "Location '{0}' is not a warehouse or distribution center",
    "rule.sameLocation": "Origin and destination must differ",
    "rule.dateOrder": "{0} must not be before {1}",
    "rule.planNeedsCarrier": "Freight order '{0}' needs a carrier to be planned",
    "rule.planNeedsDates": "Freight order '{0}' needs a planned departure and arrival to be planned",
    "rule.freightOrderClosed": "Freight order '{0}' is {1}: no shipments can be assigned",
    "rule.shipmentClosed": "Shipment '{0}' is {1}: no deliveries can be assigned",
    "rule.shipmentNeedsDeliveries": "Shipment '{0}' has no deliveries",
    "rule.deliveriesNotPacked": "{1} deliveries of shipment '{0}' are not packed yet",
    "rule.deliveryNeedsItems": "Delivery '{0}' has no items",
    "rule.deliveryLocked": "Delivery '{0}' is {1}: its items cannot be changed",
    "rule.deliveryInUse": "Delivery '{0}' is still used by {1} open warehouse orders",
    "rule.deliveryClosed": "Delivery '{0}' is {1}: no warehouse orders can be created for it",
    "rule.orderLocked": "Warehouse order '{0}' is {1}: its tasks cannot be changed",
    "rule.orderNeedsTasks": "Warehouse order '{0}' has no tasks",
    "rule.orderNotReleased": "Warehouse order '{0}' is not released yet",
    "rule.openTasks": "{1} tasks of warehouse order '{0}' are still open",
    "rule.taskNeedsSource": "A {0} task needs a source bin",
    "rule.taskNeedsDestination": "A {0} task needs a destination bin",
    "rule.sameBin": "Source and destination bin must differ",
    "rule.taskLocked": "Warehouse task '{0}' is {1} and cannot be changed",
    "rule.seedNotEmpty": "Tenant '{0}' already has carriers or locations: demo content needs an empty tenant",
    "rule.lockSelf": "You cannot lock your own account",
    "rule.deleteSelf": "You cannot delete your own account",
    "rule.lastAdmin": "The last administrator cannot be removed, locked or lose the Admin scope",
    "rule.adminRoleScopes": "The scopes of the built-in Administrator role cannot be changed",
    "rule.builtInRole": "The built-in role '{0}' cannot be deleted",
    "rule.roleInUse": "Role '{0}' is still assigned to {1} users",
    "rule.noAdminLeft": "Without the Admin scope of role '{0}' no administrator would remain",
    // ── auth ──────────────────────────────────────────────────────────────────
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
    // ── term ──────────────────────────────────────────────────────────────────
    "term.carrier": "Frachtführer",
    "term.location": "Lokation",
    "term.freightOrder": "Frachtauftrag",
    "term.shipment": "Sendung",
    "term.delivery": "Lieferung",
    "term.deliveryItem": "Lieferposition",
    "term.warehouseOrder": "Lagerauftrag",
    "term.warehouseTask": "Lageraufgabe",
    "term.role": "Rolle",
    "term.user": "Benutzer",
    "term.logEntry": "Protokolleintrag",
    "term.resource": "Ressource",
    // ── field ─────────────────────────────────────────────────────────────────
    "field.id": "ID",
    "field.actualArrival": "Tatsächliche Ankunft",
    "field.actualDate": "Ist-Datum",
    "field.actualDeparture": "Tatsächliche Abfahrt",
    "field.assignedTo": "Zugeordnet an",
    "field.carrierId": "Frachtführer",
    "field.city": "Ort",
    "field.code": "Kürzel",
    "field.confirmedQuantity": "Bestätigte Menge",
    "field.contactEmail": "Kontakt-E-Mail",
    "field.contactPhone": "Kontakttelefon",
    "field.country": "Land",
    "field.date": "Datum",
    "field.deliveryAddress": "Lieferadresse",
    "field.deliveryId": "Lieferung",
    "field.description": "Beschreibung",
    "field.destinationBin": "Nachlagerplatz",
    "field.destinationLocationId": "Ziel",
    "field.details": "Details",
    "field.direction": "Richtung",
    "field.displayName": "Anzeigename",
    "field.dueAt": "Fälligkeit",
    "field.email": "E-Mail",
    "field.eventType": "Ereignisart",
    "field.freightOrderId": "Frachtauftrag",
    "field.itemNumber": "Positionsnummer",
    "field.language": "Sprache",
    "field.locationId": "Lokation",
    "field.locationType": "Lokationstyp",
    "field.message": "Meldung",
    "field.name": "Name",
    "field.number": "Nummer",
    "field.originLocationId": "Ausgangsort",
    "field.partnerId": "Partner",
    "field.partnerName": "Partnername",
    "field.password": "Kennwort",
    "field.plannedArrival": "Geplante Ankunft",
    "field.plannedDate": "Plandatum",
    "field.plannedDeparture": "Geplante Abfahrt",
    "field.postalCode": "Postleitzahl",
    "field.productDescription": "Produktbeschreibung",
    "field.productId": "Produkt",
    "field.quantity": "Menge",
    "field.roleId": "Rolle",
    "field.shipmentId": "Sendung",
    "field.sourceBin": "Vonlagerplatz",
    "field.status": "Status",
    "field.statusMessage": "Statusmeldung",
    "field.street": "Straße",
    "field.subject": "Objekt",
    "field.taskType": "Aufgabenart",
    "field.taxId": "Steuernummer",
    "field.tenant": "Mandant",
    "field.trackingNumber": "Sendungsverfolgungsnummer",
    "field.transportMode": "Verkehrsträger",
    "field.transportModes": "Verkehrsträger",
    "field.unit": "Einheit",
    "field.userId": "Benutzer",
    "field.userName": "Benutzername",
    "field.value": "Wert",
    "field.volumeM3": "Volumen (m³)",
    "field.warehouseOrderId": "Lagerauftrag",
    "field.weightKg": "Gewicht (kg)",
    // ── error ─────────────────────────────────────────────────────────────────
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
    "error.invalidNumber": "{0} '{1}' ist ungültig (1-32 Zeichen: Großbuchstaben, Ziffern, '-', '_', '/')",
    "error.invalidBin": "{0} '{1}' ist kein gültiger Lagerplatz (1-32 Zeichen: Großbuchstaben, Ziffern, '-', '_', '.')",
    "error.invalidUnit": "Einheit '{0}' ist ungültig (1-8 Großbuchstaben oder Ziffern, z. B. PC, KG, PAL)",
    "error.invalidProduct": "{0} '{1}' ist ungültig (1-40 Zeichen ohne Leerzeichen, Kommas oder Semikolons)",
    "error.invalidCountry": "Land '{0}' ist kein ISO-Ländercode (zwei Großbuchstaben, z. B. DE)",
    "error.invalidPhone": "Telefonnummer '{0}' ist ungültig",
    "error.invalidEmail": "E-Mail-Adresse '{0}' ist ungültig",
    "error.positive": "{0} muss größer als null sein",
    "error.notNegative": "{0} darf nicht negativ sein",
    "error.tooLarge": "{0} ist zu groß",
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
    // ── rule ──────────────────────────────────────────────────────────────────
    "rule.codeExists": "{0} mit dem Kürzel '{1}' existiert bereits",
    "rule.numberExists": "{0} mit der Nummer '{1}' existiert bereits",
    "rule.transition": "{0} '{1}' kann nicht von '{2}' nach '{3}' wechseln",
    "rule.notChangeable": "{0} '{1}' kann im Status '{2}' nicht geändert werden",
    "rule.notDeletable": "{0} '{1}' kann im Status '{2}' nicht gelöscht werden (nur neue oder stornierte Belege)",
    "rule.carrierInUse": "Frachtführer '{0}' wird noch von {1} Frachtaufträgen verwendet",
    "rule.carrierInactive": "Frachtführer '{0}' ist {1} und kann keine Frachtaufträge übernehmen",
    "rule.carrierMode": "Frachtführer '{0}' bietet den Verkehrsträger '{1}' nicht an",
    "rule.carrierModes": "Ein Frachtführer benötigt mindestens einen Verkehrsträger",
    "rule.locationInUse": "Lokation '{0}' wird noch von {1} Belegen verwendet",
    "rule.locationInactive": "Lokation '{0}' ist inaktiv",
    "rule.notWarehouse": "Lokation '{0}' ist kein Lager oder Distributionszentrum",
    "rule.sameLocation": "Ausgangsort und Ziel müssen sich unterscheiden",
    "rule.dateOrder": "{0} darf nicht vor {1} liegen",
    "rule.planNeedsCarrier": "Frachtauftrag '{0}' benötigt zur Planung einen Frachtführer",
    "rule.planNeedsDates": "Frachtauftrag '{0}' benötigt zur Planung eine geplante Abfahrt und Ankunft",
    "rule.freightOrderClosed": "Frachtauftrag '{0}' ist {1}: es können keine Sendungen zugeordnet werden",
    "rule.shipmentClosed": "Sendung '{0}' ist {1}: es können keine Lieferungen zugeordnet werden",
    "rule.shipmentNeedsDeliveries": "Sendung '{0}' hat keine Lieferungen",
    "rule.deliveriesNotPacked": "{1} Lieferungen der Sendung '{0}' sind noch nicht verpackt",
    "rule.deliveryNeedsItems": "Lieferung '{0}' hat keine Positionen",
    "rule.deliveryLocked": "Lieferung '{0}' ist {1}: ihre Positionen können nicht geändert werden",
    "rule.deliveryInUse": "Lieferung '{0}' wird noch von {1} offenen Lageraufträgen verwendet",
    "rule.deliveryClosed": "Lieferung '{0}' ist {1}: es können keine Lageraufträge dafür angelegt werden",
    "rule.orderLocked": "Lagerauftrag '{0}' ist {1}: seine Aufgaben können nicht geändert werden",
    "rule.orderNeedsTasks": "Lagerauftrag '{0}' hat keine Aufgaben",
    "rule.orderNotReleased": "Lagerauftrag '{0}' ist noch nicht freigegeben",
    "rule.openTasks": "{1} Aufgaben des Lagerauftrags '{0}' sind noch offen",
    "rule.taskNeedsSource": "Eine Aufgabe der Art '{0}' benötigt einen Vonlagerplatz",
    "rule.taskNeedsDestination": "Eine Aufgabe der Art '{0}' benötigt einen Nachlagerplatz",
    "rule.sameBin": "Von- und Nachlagerplatz müssen sich unterscheiden",
    "rule.taskLocked": "Lageraufgabe '{0}' ist {1} und kann nicht geändert werden",
    "rule.seedNotEmpty": "Mandant '{0}' hat bereits Frachtführer oder Lokationen: Demo-Inhalte benötigen einen leeren Mandanten",
    "rule.lockSelf": "Sie können Ihr eigenes Konto nicht sperren",
    "rule.deleteSelf": "Sie können Ihr eigenes Konto nicht löschen",
    "rule.lastAdmin": "Der letzte Administrator kann nicht entfernt, gesperrt oder um den Admin-Scope gebracht werden",
    "rule.adminRoleScopes": "Die Scopes der eingebauten Rolle Administrator können nicht geändert werden",
    "rule.builtInRole": "Die eingebaute Rolle '{0}' kann nicht gelöscht werden",
    "rule.roleInUse": "Rolle '{0}' ist noch {1} Benutzern zugeordnet",
    "rule.noAdminLeft": "Ohne den Admin-Scope der Rolle '{0}' bliebe kein Administrator übrig",
    // ── auth ──────────────────────────────────────────────────────────────────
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
  assert(renderMessage("fr", "error.notFound", ["@term.freightOrder", "fo1"]) == "Freight order 'fo1' not found");
  assert(renderMessage("de", "error.notFound", ["@term.warehouseTask", "t1"]) == "Lageraufgabe 't1' wurde nicht gefunden");
  assert(renderMessage("de", "rule.transition", ["@term.delivery", "d1", "created", "shipped"])
      == "Lieferung 'd1' kann nicht von 'created' nach 'shipped' wechseln");
  assert(renderMessage("de", "no.such.key", []) == "no.such.key");
  assert(catalogKeys("en") == catalogKeys("de"), "the German catalog must have every English key");
}
