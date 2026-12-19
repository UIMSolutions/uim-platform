/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Resolution of a keystore lookup, as in the SAP BTP Keystore Service:
/// a keystore name is searched on the subscription level (with an
/// application and a subscription), then on the application level (with
/// an application), then on the account level — the most specific active
/// keystore wins. Names are compared case insensitively; disabled
/// keystores are skipped. The trace tells which levels were searched and
/// where the keystore was found (shown by the UI and the CLI).
module uim.platform.keystore.domain.services.resolution;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// Where a lookup searched.
struct ResolutionStep {
  KeystoreLevel level;
  string owner; /// "acme", "acme/shop", "acme/shop/s1"
  bool found;
  bool disabled; /// a keystore of the name exists here, but it is disabled
}

/// The outcome of a lookup: the keystore (Keystore.init if none) and the trace.
struct Resolution {
  Keystore keystore;
  ResolutionStep[] steps;

  bool found() const {
    return !keystore.isNull;
  }

  /// "subscription: acme/shop/s1 → -, application: acme/shop → found"
  string traceText() const {
    return steps.map!(s => cast(string) s.level ~ ": " ~ s.owner ~ " → " ~ (s.found ? "found" : s.disabled
        ? "disabled" : "-")).join(", ");
  }
}

/// Resolve a name among the candidates (the keystores of the tenant).
Resolution resolveKeystore(const Keystore[] candidates, string name, string accountId, string applicationId,
  string subscriptionId) @trusted {
  Resolution r;
  foreach (level; lookupOrder(applicationId, subscriptionId)) {
    ResolutionStep step;
    step.level = level;
    final switch (level) {
    case KeystoreLevel.subscription:
      step.owner = accountId ~ "/" ~ applicationId ~ "/" ~ subscriptionId;
      break;
    case KeystoreLevel.application:
      step.owner = accountId ~ "/" ~ applicationId;
      break;
    case KeystoreLevel.account:
      step.owner = accountId;
      break;
    }
    foreach (k; candidates) {
      if (k.level != level || k.owner != step.owner || !sameName(k.name, name))
        continue;
      if (!k.isActive) {
        step.disabled = true;
        continue;
      }
      step.found = true;
      r.keystore = cast(Keystore) k;
      break;
    }
    r.steps ~= step;
    if (step.found)
      break;
  }
  return r;
}

///
unittest {
  Keystore account, app, sub, otherApp;
  account.id = KeystoreId("a");
  account.name = "client.p12";
  account.accountId = "acme";
  app = account;
  app.id = KeystoreId("b");
  app.level = KeystoreLevel.application;
  app.applicationId = "shop";
  sub = app;
  sub.id = KeystoreId("c");
  sub.level = KeystoreLevel.subscription;
  sub.subscriptionId = "s1";
  otherApp = app;
  otherApp.id = KeystoreId("d");
  otherApp.applicationId = "crm";
  auto all = [account, app, sub, otherApp];

  auto r = resolveKeystore(all, "CLIENT.p12", "acme", "shop", "s1");
  assert(r.found && r.keystore.id.value == "c" && r.steps.length == 1, "subscription first");
  r = resolveKeystore(all, "client.p12", "acme", "shop", "s2");
  assert(r.keystore.id.value == "b" && r.steps.length == 2 && !r.steps[0].found, "then the application");
  r = resolveKeystore(all, "client.p12", "acme", "web", "");
  assert(r.keystore.id.value == "a" && r.steps.length == 2, "then the account");
  assert(r.traceText == "application: acme/web → -, account: acme → found", r.traceText);
  r = resolveKeystore(all, "client.p12", "other", "shop", "s1");
  assert(!r.found && r.steps.length == 3);

  all[2].status = KeystoreStatus.disabled;
  r = resolveKeystore(all, "client.p12", "acme", "shop", "s1");
  assert(r.keystore.id.value == "b" && r.steps[0].disabled, "disabled keystores are skipped");
}
