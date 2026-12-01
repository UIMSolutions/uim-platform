/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A SAPUI5 application registered with the flexibility service. The id is
/// the flex reference of the app (its component name, e.g.
/// "my.company.sales.orders"). Only registered, active applications within
/// their validity get adaptations, personalization and flex data.
module uim.platform.ui_flexibility.domain.entities.application;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

struct FlexApplication {
  mixin TenantEntity!FlexApplicationId;

  string name;
  string description;
  string namespace; /// SAPUI5 component namespace ("my.company.sales")
  string appVersion; /// version of the app the content was made for ("1.0.0")
  string owner; /// team or person responsible
  FlexApplicationStatus status = FlexApplicationStatus.active;
  bool adaptationEnabled = true; /// key user adaptation (CUSTOMER layer) allowed
  bool personalizationEnabled = true; /// end-user personalization (USER layer) allowed
  long validFrom; /// std time; 0 = always
  long validTo; /// std time (exclusive); 0 = unlimited

  /// True if the flex data of the app is served at the time.
  bool isServedAt(long now) const {
    return status == FlexApplicationStatus.active && (validFrom == 0 || validFrom <= now) && (validTo == 0 || now < validTo);
  }

  void validate() const {
    requireId(id.value, "applicationId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    requireMaxLength(description, 2000, "description");
    requireMaxLength(owner, 200, "owner");
    requireMaxLength(appVersion, 50, "appVersion");
    if (namespace.length && !isValidNamespace(namespace))
      throw FlxException.invalid("error.invalidNamespace", namespace);
    if (validFrom > 0 && validTo > 0 && validTo <= validFrom)
      throw FlxException.invalid("error.validity");
  }
}

///
unittest {
  FlexApplication a;
  a.id = FlexApplicationId("sales.orders");
  assert(failsWith(FlxErrorKind.invalid, () { a.validate(); }), "name required");
  a.name = "Sales Orders";
  a.namespace = "my.company.sales";
  a.validate();
  assert(a.isServedAt(1));
  a.validFrom = 10;
  a.validTo = 20;
  assert(!a.isServedAt(5) && a.isServedAt(10) && !a.isServedAt(20));
  a.validTo = 5;
  assert(failsWith(FlxErrorKind.invalid, () { a.validate(); }));
  a.validTo = 0;
  a.status = FlexApplicationStatus.inactive;
  assert(!a.isServedAt(15));
}
