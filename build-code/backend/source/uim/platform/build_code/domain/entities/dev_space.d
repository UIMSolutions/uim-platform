/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A cloud dev space (SAP Business Application Studio): a personal
/// development environment of a kind (extensions) and size, optionally for
/// a project. Its owner (or an administrator) starts and stops it; running
/// dev spaces with auto-stop are stopped by the housekeeping after
/// devSpaceAutoStopHours.
module uim.platform.build_code.domain.entities.dev_space;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

struct DevSpace {
  mixin TenantEntity!DevSpaceId;

  string name;
  ProjectId projectId; /// "" = not tied to a project
  string owner; /// user id
  DevSpaceKind kind = DevSpaceKind.fullStack;
  DevSpaceSize size = DevSpaceSize.medium;
  DevSpaceStatus status = DevSpaceStatus.stopped;
  string[] extensions; /// additional extensions
  bool autoStop = true;
  long lastStartedAt;
  long lastStoppedAt;

  bool isRunning() const {
    return status == DevSpaceStatus.running;
  }

  /// Running longer than the limit (std time hours) with auto-stop on.
  bool isIdleAt(long now, long hours) const {
    return isRunning && autoStop && hours > 0 && lastStartedAt > 0 && plusSeconds(lastStartedAt, hours * 3600) <= now;
  }

  void validate() const {
    requireId(id.value, "devSpaceId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireOptionalId(projectId.value, "projectId");
    requireText(owner, "owner");
    requireMaxLength(owner, 64, "owner");
    if (extensions.length > 30)
      throw BcdException.invalid("error.tooManyValues", "@field.extensions", "30");
    foreach (e; extensions)
      requireMaxLength(e, 100, "extensions");
  }
}

/// Built-in extensions of a dev space kind.
string[] kindExtensions(DevSpaceKind kind) pure {
  final switch (kind) {
  case DevSpaceKind.fullStack:
    return ["CDS Language Support", "SAP Fiori Tools", "SAP HANA Tools", "MTA Tools", "Joule"];
  case DevSpaceKind.fiori:
    return ["SAP Fiori Tools", "UI5 Language Assistant", "Joule"];
  case DevSpaceKind.mobile:
    return ["Mobile Development Kit", "SAP Fiori Tools", "Joule"];
  case DevSpaceKind.java:
    return ["Java Tools", "CDS Language Support", "Joule"];
  case DevSpaceKind.basic:
    return ["Basic Tools"];
  }
}

///
unittest {
  DevSpace d;
  d.id = DevSpaceId("ada-ws");
  d.name = "Ada";
  assert(failsWith(BcdErrorKind.invalid, () { d.validate(); }), "owner required");
  d.owner = "ada";
  d.validate();
  d.status = DevSpaceStatus.running;
  d.lastStartedAt = 10;
  assert(d.isIdleAt(plusSeconds(10, 3600), 1) && !d.isIdleAt(plusSeconds(10, 3599), 1) && !d.isIdleAt(10 ^^ 12, 0));
  assert(kindExtensions(DevSpaceKind.fiori).canFind("SAP Fiori Tools"));
}
