/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What consuming applications call (Lookup; import: Manage):
///
///   find    the destination by name (the service instance's first, then
///           the subaccount's), its fragments and the requested fragment
///           merged in, secrets opened, auth tokens of its authentication
///           and its certificates — the "Find a destination" answer of SAP
///           BTP; the lookup is counted and audited
///   export  the destinations as SAP BTP flat configurations (no secrets)
///   import  SAP BTP flat configurations: new names are created, existing
///           ones updated (overwrite) or skipped; every entry is validated
///           like a manual change, failures are reported per entry
module uim.platform.destination.application.usecases.lookup;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// The flat SAP BTP keys of the destination attributes (import).
private enum string[string] flatKeys = [
    "name": "name", "type": "destinationType", "url": "url", "authentication": "authentication",
    "proxytype": "proxyType", "cloudconnectorlocationid": "locationId", "description": "description",
    "user": "user", "password": "password", "clientid": "clientId", "clientsecret": "clientSecret",
    "tokenserviceurl": "tokenServiceUrl", "tokenserviceuser": "tokenServiceUser",
    "tokenservicepassword": "tokenServicePassword", "keystorelocation": "keyStoreId",
    "truststorelocation": "trustStoreId"
  ];

class LookupUseCase : DstInteractor, IFindDestinations {
  protected ManageDestinationsUseCase destinations;
  protected ISecretCipher cipher;
  protected TokenBroker tokens;

  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy,
    ManageDestinationsUseCase destinations, ISecretCipher cipher, TokenBroker tokens) {
    super(repos, clock, audit, unitOfWork, policy);
    this.destinations = destinations;
    this.cipher = cipher;
    this.tokens = tokens;
  }

  LookupResult find(LookupRequest r) {
    r.caller.require(lookupScope);
    auto t = r.tenantId;
    auto name = r.name.strip;
    requireText(name, "name");
    auto stored = selectDestination(repos.destinations.findAll(t), name, r.serviceInstance.strip);
    if (stored.isNull)
      throw DstException.notFound("destination", name);

    LookupResult result;
    result.destinationId = stored.id.value;
    result.owner = stored.level == DestinationLevel.serviceInstance ? stored.serviceInstance : "subaccount";
    result.subaccount = t.value;
    auto d = destinations.openSecrets(stored);
    string[] fragmentIds;
    foreach (id; stored.fragments) {
      auto f = repos.fragments.findById(t, FragmentId(id));
      if (f.isNull)
        continue;
      d = applyFragment(d, openFragment(f));
      result.fragments ~= f.name;
      fragmentIds ~= f.id.value;
    }
    if (r.fragment.strip.length) {
      auto wanted = r.fragment.strip;
      auto found = repos.fragments.findAll(t).filter!(f => f.name == wanted || f.id.value == wanted).array;
      if (found.length == 0)
        throw DstException.notFound("fragment", wanted);
      d = applyFragment(d, openFragment(found[0]));
      result.fragments ~= found[0].name;
      fragmentIds ~= found[0].id.value;
    }

    string[string] certificateNames;
    foreach (ref pair; [[d.keyStoreId.value, "keystore"], [d.trustStoreId.value, "truststore"]]) {
      if (pair[0].length == 0)
        continue;
      auto c = repos.certificates.findById(t, CertificateId(pair[0]));
      if (c.isNull)
        continue;
      certificateNames[c.id.value] = c.name;
      result.certificates ~= LookupCertificate(c.name, cast(string) c.kind, cast(string) c.format_,
        cipher.open(c.content), cipher.open(c.password));
    }
    result.configuration = flatConfiguration(d, certificateNames, true);
    auto cacheKey = t.value ~ "|" ~ stored.id.value ~ "|" ~ stored.updatedAt.toStdTime.to!string ~ "|"
      ~ fragmentIds.join(",");
    result.authTokens = tokens.tokensFor(d, r.userToken, cacheKey);

    // count the lookup (without touching the change stamp)
    stored.lookups++;
    stored.lastLookupAt = now;
    repos.destinations.save(stored);
    auto failedTokens = result.authTokens.count!(x => x.error.length > 0);
    emit(failedTokens ? "lookup.failed" : "lookup.done", t, r.caller.user, stored.id.value, Json([
        "name": Json(name), "fragments": Json(result.fragments.join(",")), "tokens": Json(result.authTokens.length),
        "message": Json(failedTokens ? result.authTokens.filter!(x => x.error.length > 0).front.error : "")
      ]));
    return result;
  }

  protected DestinationFragment openFragment(DestinationFragment f) {
    f.password = cipher.open(f.password);
    f.clientSecret = cipher.open(f.clientSecret);
    f.tokenServicePassword = cipher.open(f.tokenServicePassword);
    return f;
  }

  Json exportDestinations(TenantId t, const Caller caller) @trusted {
    caller.require(lookupScope);
    string[string] certificateNames;
    foreach (c; repos.certificates.findAll(t))
      certificateNames[c.id.value] = c.name;
    auto a = Json.emptyArray;
    foreach (d; repos.destinations.findAll(t)) {
      auto o = Json.emptyObject;
      foreach (e; flatConfiguration(d, certificateNames, false))
        o[e.key] = e.value;
      if (d.level == DestinationLevel.serviceInstance)
        o["InstanceId"] = d.serviceInstance;
      a ~= o;
    }
    emit("export.done", t, caller.user, t.value, Json(["destinations": Json(a.length)]));
    return a;
  }

  ImportResult importDestinations(TenantId t, Json content, bool overwrite, const Caller caller) @trusted {
    caller.require(manageScope);
    auto entries = importEntries(content);
    string[string] certificateIds; // name → id
    foreach (c; repos.certificates.findAll(t))
      certificateIds[c.name] = c.id.value;
    ImportResult r;
    batch(() {
      foreach (i, entry; entries) {
        auto label = "#" ~ (i + 1).to!string;
        try {
          if (!entry.isObject)
            throw DstException.invalid("error.importContent", "entry " ~ label ~ " is no object");
          string[] fields;
          auto input = toDestinationInput(entry, certificateIds, fields);
          label = input.name.length ? input.name : label;
          auto existing = repos.destinations.findAll(t).filter!(d => d.name == input.name && d.level == parseDomainEnumOr!DestinationLevel(input.level,
            DestinationLevel.subaccount, "level") && d.serviceInstance == input.serviceInstance).array;
          if (existing.length) {
            if (!overwrite) {
              r.skipped++;
              continue;
            }
            destinations.update(updateCommand(t, caller.copy, existing[0].id.value, input, fields));
            r.updated++;
          } else {
            auto c = createCommand(t, caller.copy, importId(t, input.name), input);
            destinations.create(c);
            r.created++;
          }
        } catch (DestinationException e) {
          r.failed++;
          r.errors ~= label ~ ": " ~ e.localized("en");
        }
      }
    });
    emit("import.done", t, caller.user, t.value, resultJson(r));
    return r;
  }

  /// The id of an imported destination: its name in lower case if free, else generated.
  protected string importId(TenantId t, string name) {
    auto id = name.toLower;
    return isValidId(id) && !repos.destinations.existsById(t, DestinationId(id)) ? id : "";
  }
}

/// The entries of an import: a JSON array, {"destinations": [...]} or a single object.
Json[] importEntries(Json content) @trusted {
  auto c = content;
  if (c.type == Json.Type.string) {
    try
      c = parseJsonString(c.get!string);
    catch (Exception e)
      throw DstException.invalid("error.importContent", "invalid JSON");
  }
  if (c.isObject && "destinations" in c)
    c = c["destinations"];
  if (c.isObject)
    return [c];
  if (c.type != Json.Type.array)
    throw DstException.invalid("error.importContent", "neither an array nor an object");
  if (c.length > 1000)
    throw DstException.invalid("error.tooManyValues", "@field.content", "1000");
  return c.get!(Json[]);
}

/// A SAP BTP flat configuration → input; fields: the members it sets.
DestinationInput toDestinationInput(Json entry, const string[string] certificateIds, ref string[] fields) @trusted {
  import std.traits : FieldNameTuple;

  DestinationInput input;
  string[] properties;
  foreach (string key, value; entry) {
    if (value.type == Json.Type.null_)
      continue;
    auto text = value.type == Json.Type.string ? value.get!string : value.toString;
    if (key == "InstanceId") {
      input.level = cast(string) DestinationLevel.serviceInstance;
      input.serviceInstance = text;
      continue;
    }
    auto member = key.toLower in flatKeys;
    if (member is null) {
      properties ~= key ~ "=" ~ text;
      continue;
    }
    if (*member == "keyStoreId" || *member == "trustStoreId") {
      auto id = text in certificateIds;
      if (id is null)
        throw DstException.notFound("certificate", text);
      text = *id;
    }
    static foreach (name; FieldNameTuple!DestinationInput)
      static if (is(typeof(__traits(getMember, input, name)) == string))
        if (*member == name)
          __traits(getMember, input, name) = text;
  }
  requireText(input.name, "name");
  input.properties = properties;
  static foreach (name; FieldNameTuple!DestinationInput)
    if (!["fragments", "status"].canFind(name))
      fields ~= name;
  return input;
}

///
unittest {
  string[] fields;
  auto i = toDestinationInput(Json(["Name": Json("ERP"), "Type": Json("HTTP"), "URL": Json("https://erp"),
      "Authentication": Json("BasicAuthentication"), "User": Json("u"), "Password": Json("p"),
      "sap-client": Json("100"), "TrustStoreLocation": Json("erp.pem")]), ["erp.pem": "c1"], fields);
  assert(i.name == "ERP" && i.url == "https://erp" && i.password == "p" && i.trustStoreId == "c1");
  assert(i.properties == ["sap-client=100"] && fields.canFind("password") && !fields.canFind("status"));
  assert(failsWith(DstErrorKind.notFound, () {
      string[] f;
      toDestinationInput(Json(["Name": Json("x"), "KeyStoreLocation": Json("missing.p12")]), null, f);
    }));
  assert(importEntries(Json(`[{"Name":"a"},{"Name":"b"}]`)).length == 2);
  assert(importEntries(Json(["destinations": Json([Json(["Name": Json("a")])])])).length == 1);
  assert(failsWith(DstErrorKind.invalid, () { importEntries(Json("{oops")); }));
}
