/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An item of a delivery: a quantity of a product with its unit, weight and
/// volume. Items change only while the delivery is new (created).
module uim.platform.logistic_management.domain.entities.delivery_item;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct DeliveryItem {
  mixin TenantEntity!DeliveryItemId;

  DeliveryId deliveryId;
  string itemNumber; /// "000010", "000020", … per delivery
  string productId;
  string productDescription;
  double quantity = 0;
  string unit = defaultUnit;
  double weightKg = 0; /// of the whole item
  double volumeM3 = 0;

  void validate() const {
    requireId(id.value, "id");
    if (deliveryId.isNull)
      throw LgmException.invalid("error.required", "@field.deliveryId");
    requireText(itemNumber, "itemNumber");
    requireMaxLength(itemNumber, 10, "itemNumber");
    requireProduct(productId);
    requireMaxLength(productDescription, 200, "productDescription");
    requireAmount(quantity, "quantity", true);
    requireUnit(unit);
    requireAmount(weightKg, "weightKg");
    requireAmount(volumeM3, "volumeM3");
  }
}

/// The next item number of a delivery: the highest numeric one + 10, six digits.
string nextItemNumber(const string[] existing) pure {
  long highest;
  foreach (n; existing)
    if (n.length && n.length <= 10 && n.all!(c => c >= '0' && c <= '9'))
      highest = max(highest, n.to!long);
  return format("%06d", (highest / 10 + 1) * 10);
}

///
unittest {
  DeliveryItem i;
  i.id = DeliveryItemId("i1");
  i.deliveryId = DeliveryId("d1");
  i.itemNumber = "000010";
  i.productId = "MAT-100";
  assert(failsWith(LgmErrorKind.invalid, () { i.validate(); }), "quantity must be positive");
  i.quantity = 5;
  i.validate();
  i.unit = "pieces";
  assert(failsWith(LgmErrorKind.invalid, () { i.validate(); }));
  assert(nextItemNumber([]) == "000010" && nextItemNumber(["000010", "000020"]) == "000030");
  assert(nextItemNumber(["000015", "x"]) == "000020");
}
