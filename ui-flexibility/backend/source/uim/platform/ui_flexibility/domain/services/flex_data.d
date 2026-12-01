/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The flex data of an application for one user: what a SAPUI5 app applies
/// at start-up — the delivered layers, the CUSTOMER layer of the served
/// version (the active one, or the draft for key users previewing it) and the
/// USER layer of the user, in apply order.
module uim.platform.ui_flexibility.domain.services.flex_data;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

struct FlexData {
  FlexApplication application;
  FlexVersion served; /// the CUSTOMER layer version (isNull: none yet)
  bool draft; /// the served version is the draft (preview)
  bool available = true; /// false: the application is inactive or outside its validity
  string user;
  FlexChange[] changes;
  FlexVariant[] variants;
  FlexPersonalization[] personalizations;

  /// A cache tag of the content (changes when anything served changes).
  string etag() const @trusted {
    import std.digest.sha : sha1Of;
    import std.digest : toHexString;

    string text = application.id.value ~ "|" ~ served.id.value ~ "|" ~ user;
    foreach (c; changes)
      text ~= "|c" ~ c.id.value ~ ":" ~ c.updatedAt.to!string;
    foreach (v; variants)
      text ~= "|v" ~ v.id.value ~ ":" ~ v.updatedAt.to!string;
    foreach (p; personalizations)
      text ~= "|p" ~ p.id.value ~ ":" ~ p.updatedAt.to!string;
    return toHexString(sha1Of(text))[0 .. 16].idup;
  }
}

/// Select and order the content served to the user.
FlexData assembleFlexData(FlexApplication app, FlexVersion served, bool draft, string user, bool available,
  FlexChange[] changes, FlexVariant[] variants, FlexPersonalization[] personalizations) {
  FlexData d;
  d.application = app;
  d.served = served;
  d.draft = draft;
  d.user = user;
  d.available = available;
  if (!available)
    return d;

  bool serves(E)(const E e) {
    final switch (e.layer) {
    case FlexLayer.vendor:
    case FlexLayer.partner:
    case FlexLayer.customerBase:
      return true;
    case FlexLayer.customer:
      return !served.isNull && e.versionId == served.id;
    case FlexLayer.user:
      return app.personalizationEnabled && e.userId == user;
    }
  }

  d.changes = changes.filter!(c => c.applicationId == app.id && serves(c)).array;
  d.changes.sort!((a, b) => appliesBefore(a, b));
  d.variants = variants.filter!(v => v.applicationId == app.id && (v.layer == FlexLayer.user
      ? app.personalizationEnabled && v.isVisibleTo(user) : serves(v))).array;
  d.variants.sort!((a, b) => appliesBefore(a, b));
  if (app.personalizationEnabled)
    d.personalizations = personalizations.filter!(p => p.applicationId == app.id && p.userId == user).array;
  return d;
}

///
unittest {
  FlexApplication app;
  app.id = FlexApplicationId("sales");
  FlexVersion active;
  active.id = FlexVersionId("v1");
  FlexChange delivered, adapted, otherVersion, mine, theirs;
  delivered.applicationId = adapted.applicationId = otherVersion.applicationId = mine.applicationId = theirs.applicationId = app.id;
  delivered.id = FlexChangeId("d");
  delivered.layer = FlexLayer.vendor;
  delivered.createdAt = 50;
  adapted.id = FlexChangeId("a");
  adapted.versionId = active.id;
  otherVersion.id = FlexChangeId("o");
  otherVersion.versionId = FlexVersionId("v0");
  mine.id = FlexChangeId("m");
  mine.layer = FlexLayer.user;
  mine.userId = "ada";
  theirs.id = FlexChangeId("t");
  theirs.layer = FlexLayer.user;
  theirs.userId = "bob";
  FlexVariant publicOfBob;
  publicOfBob.applicationId = app.id;
  publicOfBob.userId = "bob";
  publicOfBob.visibility = FlexVisibility.public_;
  auto d = assembleFlexData(app, active, false, "ada", true, [mine, theirs, otherVersion, adapted, delivered],
    [publicOfBob], null);
  assert(d.changes.map!(c => c.id.value).array == ["d", "a", "m"], d.changes.map!(c => c.id.value).array.to!string);
  assert(d.variants.length == 1 && d.etag.length == 16);
  app.personalizationEnabled = false;
  assert(assembleFlexData(app, active, false, "ada", true, [mine, adapted], [publicOfBob], null).changes.length == 1);
  assert(assembleFlexData(app, active, false, "ada", false, [mine, adapted], null, null).changes.length == 0);
}
