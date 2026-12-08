/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The status networks. A status change is allowed if the target is a
/// successor of the current status; final statuses have none.
///
///   ServiceInstance  provisioning → active | failed;  active → updating | stopped | deleting;
///                    updating → active | failed;  stopped → active | deleting;
///                    failed → provisioning | deleting;  deleting → deleted
///   Backup           requested → running | failed;  running → completed | failed
module uim.platform.alert_notification.domain.services.transitions;

import std.traits : EnumMembers;
import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

InstanceStatus[] successors(InstanceStatus s) pure {
  final switch (s) {
  case InstanceStatus.provisioning:
    return [InstanceStatus.active, InstanceStatus.failed];
  case InstanceStatus.active:
    return [InstanceStatus.updating, InstanceStatus.stopped, InstanceStatus.deleting];
  case InstanceStatus.updating:
    return [InstanceStatus.active, InstanceStatus.failed];
  case InstanceStatus.stopped:
    return [InstanceStatus.active, InstanceStatus.deleting];
  case InstanceStatus.failed:
    return [InstanceStatus.provisioning, InstanceStatus.deleting];
  case InstanceStatus.deleting:
    return [InstanceStatus.deleted];
  case InstanceStatus.deleted:
    return [];
  }
}

BackupStatus[] successors(BackupStatus s) pure {
  final switch (s) {
  case BackupStatus.requested:
    return [BackupStatus.running, BackupStatus.failed];
  case BackupStatus.running:
    return [BackupStatus.completed, BackupStatus.failed];
  case BackupStatus.completed:
  case BackupStatus.failed:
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

/// Deprovisioning (deleting, deleted) needs Provision; every other
/// instance status change (start, stop, finish an operation) is operation.
string statusChangeScope(InstanceStatus to) pure {
  return to == InstanceStatus.deleting || to == InstanceStatus.deleted ? provisionScope : operateScope;
}

/// The status an asynchronous operation reaches when the broker finishes
/// it (housekeeping): provisioning / updating → active, deleting → deleted.
/// Other statuses stay.
InstanceStatus completedStatus(InstanceStatus s) pure {
  switch (s) {
  case InstanceStatus.provisioning:
  case InstanceStatus.updating:
    return InstanceStatus.active;
  case InstanceStatus.deleting:
    return InstanceStatus.deleted;
  default:
    return s;
  }
}

///
unittest {
  with (InstanceStatus) {
    assert(canTransition(provisioning, active) && !canTransition(provisioning, stopped));
    assert(canTransition(active, stopped) && canTransition(stopped, active) && !canTransition(stopped, updating));
    assert(canTransition(failed, provisioning) && !canTransition(deleted, active) && isFinal(deleted));
    assert(statusChangeScope(deleting) == provisionScope && statusChangeScope(stopped) == operateScope);
    assert(completedStatus(updating) == active && completedStatus(deleting) == deleted && completedStatus(stopped) == stopped);
    foreach (s; [EnumMembers!InstanceStatus]) {
      foreach (n; successors(s))
        assert(n != s);
      // every pending status completes along the network
      if (completedStatus(s) != s)
        assert(canTransition(s, completedStatus(s)));
    }
  }
  assert(canTransition(BackupStatus.requested, BackupStatus.running) && isFinal(BackupStatus.completed));
  assert(failsWith(AnsErrorKind.ruleViolation, () {
      requireTransition(BackupStatus.requested, BackupStatus.completed, "backup", "b1");
    }));
}
