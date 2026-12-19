/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Requests and results of the lookups — what a consuming application
/// gets: a keystore with its file, password and entries, or a stored
/// password.
module uim.platform.keystore.application.dtos.lookup;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// A keystore by name in the lookup order of SAP BTP.
struct LookupRequest {
  TenantId tenantId;
  Caller caller;
  string name; /// keystore name (case insensitive)
  string accountId; /// "" = the tenant
  string applicationId; /// "" = account level only
  string subscriptionId; /// "" = no subscription level
}

/// An entry of a looked up keystore (content opened).
struct LookupEntry {
  string alias_;
  string entryType;
  string format;
  string keyAlgorithm;
  string subject;
  string issuer;
  string serialNumber;
  string fingerprint;
  long validFrom;
  long validTo;
  string content;
}

struct LookupResult {
  string keystoreId;
  string name;
  string format;
  string level;
  string owner; /// "acme", "acme/shop", "acme/shop/s1"
  string content; /// PEM text or base64 of the file
  string password; /// "" if none is stored
  string fingerprint;
  long sizeBytes;
  LookupEntry[] entries;
  ResolutionStep[] steps; /// how a lookup by name searched (empty for a download)

  Json toJson() const @trusted {
    auto j = Json.emptyObject;
    j["id"] = keystoreId;
    j["name"] = name;
    j["format"] = format;
    j["level"] = level;
    j["owner"] = owner;
    j["content"] = content;
    j["password"] = password.length ? Json(password) : Json(null);
    j["fingerprint"] = fingerprint;
    j["sizeBytes"] = sizeBytes;
    auto list = Json.emptyArray;
    foreach (e; entries) {
      auto o = Json.emptyObject;
      o["alias"] = e.alias_;
      o["entryType"] = e.entryType;
      o["format"] = e.format;
      o["keyAlgorithm"] = e.keyAlgorithm;
      o["subject"] = e.subject;
      o["issuer"] = e.issuer;
      o["serialNumber"] = e.serialNumber;
      o["fingerprint"] = e.fingerprint;
      o["validFrom"] = isoTimeText(e.validFrom).length ? Json(isoTimeText(e.validFrom)) : Json(null);
      o["validTo"] = isoTimeText(e.validTo).length ? Json(isoTimeText(e.validTo)) : Json(null);
      o["content"] = e.content;
      list ~= o;
    }
    j["entries"] = list;
    auto trace = Json.emptyArray;
    foreach (s; steps)
      trace ~= Json([
        "level": Json(cast(string) s.level), "owner": Json(s.owner), "found": Json(s.found),
        "disabled": Json(s.disabled)
      ]);
    j["resolution"] = trace;
    return j;
  }
}

/// A stored password by alias.
struct PasswordRequest {
  TenantId tenantId;
  Caller caller;
  string alias_;
  string accountId; /// "" = the tenant
  string applicationId;
}

struct PasswordResult {
  string id;
  string alias_;
  string accountId;
  string applicationId;
  string keystoreId;
  string password;

  Json toJson() const {
    auto j = Json.emptyObject;
    j["id"] = id;
    j["alias"] = alias_;
    j["accountId"] = accountId;
    j["applicationId"] = applicationId.length ? Json(applicationId) : Json(null);
    j["keystoreId"] = keystoreId.length ? Json(keystoreId) : Json(null);
    j["password"] = password;
    return j;
  }
}

///
unittest {
  LookupResult r;
  r.keystoreId = "k1";
  r.name = "client.p12";
  r.entries = [LookupEntry("client", "certificate", "pem")];
  r.steps = [ResolutionStep(KeystoreLevel.application, "acme/shop", true)];
  auto j = r.toJson();
  assert(j["password"].type == Json.Type.null_ && j["entries"][0]["alias"].get!string == "client");
  assert(j["resolution"][0]["level"].get!string == "application" && j["resolution"][0]["found"].get!bool);
  assert(PasswordResult("p1", "erp", "acme", "", "", "s3cret").toJson()["applicationId"].type == Json.Type.null_);
}
