/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A warehouse task: one movement or count of a product in a warehouse —
/// picking from a source bin, put-away to a destination bin, a transfer
/// between two bins, packing or counting. Confirming records the confirmed
/// quantity (differences are allowed) and the time.
module uim.platform.logistic_management.domain.entities.warehouse_task;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct WarehouseTask {
  mixin TenantEntity!WarehouseTaskId;

  string number; /// "WT-000001" (unique per tenant)
  WarehouseTaskType taskType = WarehouseTaskType.picking;
  WarehouseTaskStatus status = WarehouseTaskStatus.created;
  WarehouseOrderId warehouseOrderId;
  LocationId locationId; /// the warehouse of the order
  string sourceBin;
  string destinationBin;
  string productId;
  string productDescription;
  double quantity = 0;
  double confirmedQuantity = 0;
  string unit = defaultUnit;
  string assignedTo;
  long confirmedAt;

  bool isOpen() const {
    return status != WarehouseTaskStatus.confirmed && status != WarehouseTaskStatus.cancelled;
  }

  /// Planning data may change until the task starts.
  bool isChangeable() const {
    return status == WarehouseTaskStatus.created || status == WarehouseTaskStatus.queued;
  }

  void validate() const {
    requireId(id.value, "id");
    requireDocumentNumber(number);
    if (warehouseOrderId.isNull)
      throw LgmException.invalid("error.required", "@field.warehouseOrderId");
    requireOptionalBin(sourceBin, "sourceBin");
    requireOptionalBin(destinationBin, "destinationBin");
    requireBins(taskType, sourceBin, destinationBin);
    requireProduct(productId);
    requireMaxLength(productDescription, 200, "productDescription");
    requireAmount(quantity, "quantity", true);
    requireAmount(confirmedQuantity, "confirmedQuantity");
    requireUnit(unit);
    requireMaxLength(assignedTo, 64, "assignedTo");
  }
}

/// Picking, transfer and counting need a source bin; put-away and transfer
/// a destination bin; a transfer moves to a different bin.
void requireBins(WarehouseTaskType type, string sourceBin, string destinationBin) {
  auto needsSource = type == WarehouseTaskType.picking || type == WarehouseTaskType.transfer
    || type == WarehouseTaskType.counting;
  auto needsDestination = type == WarehouseTaskType.putaway || type == WarehouseTaskType.transfer;
  if (needsSource && sourceBin.length == 0)
    throw LgmException.ruleViolation("rule.taskNeedsSource", cast(string) type);
  if (needsDestination && destinationBin.length == 0)
    throw LgmException.ruleViolation("rule.taskNeedsDestination", cast(string) type);
  if (type == WarehouseTaskType.transfer && sourceBin == destinationBin)
    throw LgmException.ruleViolation("rule.sameBin");
}

///
unittest {
  WarehouseTask t;
  t.id = WarehouseTaskId("t1");
  t.number = "WT-000001";
  t.warehouseOrderId = WarehouseOrderId("wo1");
  t.productId = "MAT-100";
  t.quantity = 2;
  assert(failsWith(LgmErrorKind.ruleViolation, () { t.validate(); }), "picking needs a source bin");
  t.sourceBin = "A-01-01";
  t.validate();
  t.taskType = WarehouseTaskType.transfer;
  assert(failsWith(LgmErrorKind.ruleViolation, () { t.validate(); }), "transfer needs a destination");
  t.destinationBin = "A-01-01";
  assert(failsWith(LgmErrorKind.ruleViolation, () { t.validate(); }), "same bin");
  t.destinationBin = "B-02-01";
  t.validate();
  t.taskType = WarehouseTaskType.packing;
  t.sourceBin = t.destinationBin = "";
  t.validate();
  assert(t.isOpen && t.isChangeable);
}
