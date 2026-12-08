/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The status network of a delivery. A status change is allowed if the
/// target is a successor of the current status (a retry keeps "pending").
///
///   Delivery  pending → delivered | failed;  failed → pending (manual retry)
module uim.platform.alert_notification.domain.services.transitions;

import std.traits : EnumMembers;
import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

DeliveryStatus[] successors(DeliveryStatus s) pure {
  final switch (s) {
  case DeliveryStatus.pending:
    return [DeliveryStatus.delivered, DeliveryStatus.failed];
  case DeliveryStatus.failed:
    return [DeliveryStatus.pending];
  case DeliveryStatus.delivered:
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
    throw AnsException.ruleViolation("rule.transition", "@term." ~ term, id, cast(string) from, cast(string) to);
}

///
unittest {
  with (DeliveryStatus) {
    assert(canTransition(pending, delivered) && canTransition(failed, pending) && !canTransition(delivered, pending));
    assert(isFinal(delivered) && !isFinal(failed));
    foreach (st; [EnumMembers!DeliveryStatus])
      foreach (n; successors(st))
        assert(n != st);
  }
  assert(failsWith(AnsErrorKind.ruleViolation, () {
      requireTransition(DeliveryStatus.delivered, DeliveryStatus.pending, "delivery", "d1");
    }));
}
