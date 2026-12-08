/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The status networks of the logistics documents. A status change is
/// allowed if the target is a successor of the current status; final
/// statuses (delivered, completed, confirmed, cancelled) have none.
///
///   FreightOrder    draft → planned | cancelled;  planned → draft | inTransit | cancelled;
///                   inTransit → delivered
///   Shipment        created → inProgress | cancelled;  inProgress → shipped | cancelled;
///                   shipped → delivered
///   Delivery        created → picking | cancelled;  picking → packed | cancelled;
///                   packed → shipped | cancelled;  shipped → delivered
///   WarehouseOrder  created → released | cancelled;  released → inProgress | cancelled;
///                   inProgress → completed | cancelled
///   WarehouseTask   created → queued | inProgress | cancelled;  queued → inProgress | cancelled;
///                   inProgress → confirmed | cancelled
module uim.platform.logistic_management.domain.services.transitions;

import std.traits : EnumMembers;
import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

FreightOrderStatus[] successors(FreightOrderStatus s) pure {
  final switch (s) {
  case FreightOrderStatus.draft:
    return [FreightOrderStatus.planned, FreightOrderStatus.cancelled];
  case FreightOrderStatus.planned:
    return [FreightOrderStatus.draft, FreightOrderStatus.inTransit, FreightOrderStatus.cancelled];
  case FreightOrderStatus.inTransit:
    return [FreightOrderStatus.delivered];
  case FreightOrderStatus.delivered:
  case FreightOrderStatus.cancelled:
    return [];
  }
}

ShipmentStatus[] successors(ShipmentStatus s) pure {
  final switch (s) {
  case ShipmentStatus.created:
    return [ShipmentStatus.inProgress, ShipmentStatus.cancelled];
  case ShipmentStatus.inProgress:
    return [ShipmentStatus.shipped, ShipmentStatus.cancelled];
  case ShipmentStatus.shipped:
    return [ShipmentStatus.delivered];
  case ShipmentStatus.delivered:
  case ShipmentStatus.cancelled:
    return [];
  }
}

DeliveryStatus[] successors(DeliveryStatus s) pure {
  final switch (s) {
  case DeliveryStatus.created:
    return [DeliveryStatus.picking, DeliveryStatus.cancelled];
  case DeliveryStatus.picking:
    return [DeliveryStatus.packed, DeliveryStatus.cancelled];
  case DeliveryStatus.packed:
    return [DeliveryStatus.shipped, DeliveryStatus.cancelled];
  case DeliveryStatus.shipped:
    return [DeliveryStatus.delivered];
  case DeliveryStatus.delivered:
  case DeliveryStatus.cancelled:
    return [];
  }
}

WarehouseOrderStatus[] successors(WarehouseOrderStatus s) pure {
  final switch (s) {
  case WarehouseOrderStatus.created:
    return [WarehouseOrderStatus.released, WarehouseOrderStatus.cancelled];
  case WarehouseOrderStatus.released:
    return [WarehouseOrderStatus.inProgress, WarehouseOrderStatus.cancelled];
  case WarehouseOrderStatus.inProgress:
    return [WarehouseOrderStatus.completed, WarehouseOrderStatus.cancelled];
  case WarehouseOrderStatus.completed:
  case WarehouseOrderStatus.cancelled:
    return [];
  }
}

WarehouseTaskStatus[] successors(WarehouseTaskStatus s) pure {
  final switch (s) {
  case WarehouseTaskStatus.created:
    return [WarehouseTaskStatus.queued, WarehouseTaskStatus.inProgress, WarehouseTaskStatus.cancelled];
  case WarehouseTaskStatus.queued:
    return [WarehouseTaskStatus.inProgress, WarehouseTaskStatus.cancelled];
  case WarehouseTaskStatus.inProgress:
    return [WarehouseTaskStatus.confirmed, WarehouseTaskStatus.cancelled];
  case WarehouseTaskStatus.confirmed:
  case WarehouseTaskStatus.cancelled:
    return [];
  }
}

bool canTransition(E)(E from, E to) pure if (is(E == enum)) {
  return successors(from).canFind(to);
}

bool isFinal(E)(E status) pure if (is(E == enum)) {
  return successors(status).length == 0;
}

/// Throws ruleViolation "<Term> '<id>' cannot change from '<from>' to '<to>'".
void requireTransition(E)(E from, E to, string term, string id) if (is(E == enum)) {
  if (!canTransition(from, to))
    throw LgmException.ruleViolation("rule.transition", "@term." ~ term, id, cast(string) from, cast(string) to);
}

/// Cancelling is planning (Plan); every other status change is execution (Execute).
string statusChangeScope(E)(E to) pure if (is(E == enum)) {
  return (cast(string) to) == "cancelled" ? planScope : executeScope;
}

/// The status of a warehouse order after one of its tasks changed: a
/// released order is in progress once a task started or finished; an order
/// in progress is completed when no task is open and at least one was
/// confirmed. Other statuses stay.
WarehouseOrderStatus orderStatusAfterTasks(WarehouseOrderStatus current, const WarehouseTaskStatus[] tasks) pure {
  auto started = tasks.any!(t => t == WarehouseTaskStatus.inProgress || t == WarehouseTaskStatus.confirmed);
  auto open = tasks.any!(t => !isFinal(t));
  auto confirmed = tasks.any!(t => t == WarehouseTaskStatus.confirmed);
  auto status = current;
  if (status == WarehouseOrderStatus.released && started)
    status = WarehouseOrderStatus.inProgress;
  if (status == WarehouseOrderStatus.inProgress && !open && confirmed)
    status = WarehouseOrderStatus.completed;
  return status;
}

///
unittest {
  assert(canTransition(FreightOrderStatus.draft, FreightOrderStatus.planned));
  assert(!canTransition(FreightOrderStatus.draft, FreightOrderStatus.inTransit));
  assert(canTransition(FreightOrderStatus.planned, FreightOrderStatus.draft));
  assert(!canTransition(FreightOrderStatus.inTransit, FreightOrderStatus.cancelled));
  assert(canTransition(DeliveryStatus.packed, DeliveryStatus.shipped) && !canTransition(DeliveryStatus.shipped,
      DeliveryStatus.cancelled));
  assert(canTransition(WarehouseTaskStatus.created, WarehouseTaskStatus.inProgress));
  assert(!canTransition(WarehouseTaskStatus.queued, WarehouseTaskStatus.confirmed));
  assert(isFinal(ShipmentStatus.delivered) && isFinal(WarehouseOrderStatus.cancelled) && !isFinal(DeliveryStatus.packed));
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      requireTransition(ShipmentStatus.created, ShipmentStatus.delivered, "shipment", "s1");
    }));
  assert(statusChangeScope(DeliveryStatus.cancelled) == planScope && statusChangeScope(DeliveryStatus.packed) == executeScope);
  with (WarehouseTaskStatus) {
    assert(orderStatusAfterTasks(WarehouseOrderStatus.released, [queued, inProgress]) == WarehouseOrderStatus.inProgress);
    assert(orderStatusAfterTasks(WarehouseOrderStatus.released, [confirmed, cancelled]) == WarehouseOrderStatus.completed);
    assert(orderStatusAfterTasks(WarehouseOrderStatus.inProgress, [cancelled, cancelled]) == WarehouseOrderStatus.inProgress);
    assert(orderStatusAfterTasks(WarehouseOrderStatus.created, [confirmed]) == WarehouseOrderStatus.created);
  }
  // every successor is a valid enum member and no final status has successors
  foreach (s; [EnumMembers!DeliveryStatus])
    foreach (n; successors(s))
      assert(n != s);
}
