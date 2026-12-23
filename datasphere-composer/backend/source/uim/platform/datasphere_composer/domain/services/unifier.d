/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The unification pipeline (pure):
///
///   map       source attributes → profile attributes (attribute mappings in
///             sortOrder, joined with their delimiter; identifier mappings
///             fill identifiers that are still empty; transformations; the
///             full name is derived from first and last name if missing)
///   match     rules by priority: deterministic (equal normalized values)
///             or probabilistic (similarity ≥ matchThreshold, compared
///             within blocks of the same first character)
///   guard     preventMerge and unique rules refuse merges of profiles whose
///             identifiers differ
///   survive   every attribute takes the value of the best record: quality
///             rank, then recency (timestamp attribute), then id
module uim.platform.datasphere_composer.domain.services.unifier;

import std.algorithm.comparison : levenshteinDistance;
import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// Records compared per block of a probabilistic rule (beyond: deterministic only).
enum size_t maxProbabilisticBlock = 2000;

/// A source record mapped onto profile attributes.
struct MappedRecord {
  string id;
  string productId;
  string configId;
  int rank; /// rankOrder of the quality rank (smaller is better)
  long recency; /// std time of the record
  string[string] values; /// profile attribute → value
  string[] disabledRules;
}

struct UnificationResult {
  int totalInputRecords;
  int processedRecords;
  int failedRecords;
  int matches;
  int preventedMerges;
  int mergedProfiles;
  CustomerProfile[] profiles; /// id, attributes and sources set; tenant and audit fields not
  string[] log;
}

/// The time of a record from its timestamp attribute (std time; 0 if unreadable).
long parseRecordTime(string text, TimestampFormat format) @trusted {
  import std.datetime : unixTimeToStdTime;

  auto t = text.strip;
  if (t.length == 0)
    return 0;
  try {
    final switch (format) {
    case TimestampFormat.unixSeconds:
      return unixTimeToStdTime(t.to!long);
    case TimestampFormat.unixMillis:
      auto ms = t.to!long;
      return unixTimeToStdTime(ms / 1000) + (ms % 1000) * 10_000;
    case TimestampFormat.microsoftJson:
      auto open = t.indexOf('('), close = t.indexOf(')');
      if (open < 0 || close <= open)
        return 0;
      auto inner = t[open + 1 .. close];
      auto sign = inner.indexOfAny("+-", 1);
      auto ms = (sign > 0 ? inner[0 .. sign] : inner).to!long;
      return unixTimeToStdTime(ms / 1000) + (ms % 1000) * 10_000;
    case TimestampFormat.iso:
    case TimestampFormat.custom:
      if (t.length == 10)
        return SysTime(Date.fromISOExtString(t), UTC()).stdTime;
      return SysTime.fromISOExtString(t).stdTime;
    }
  } catch (Exception) {
    return 0;
  }
}

/// Map a source record with the configuration of its data product. An
/// unreadable record maps to no values.
MappedRecord mapRecord(const SourceRecord r, const DataSourceConfig c, const AttributeMapping[] mappings) {
  MappedRecord m;
  m.id = r.id.value;
  m.productId = r.dataProductId.value;
  m.configId = c.id.value;
  m.rank = rankOrder(c.qualityRank);
  m.disabledRules = c.disabledRuleIds.dup;
  auto source = r.values;
  foreach (a; mappings) {
    auto v = transformValue(source.get(a.sourceAttributeName, ""), a.transformation, a.transformationParameter).strip;
    if (v.length == 0)
      continue;
    if (auto existing = a.targetAttributeName in m.values)
      *existing ~= a.delimiter ~ v;
    else
      m.values[a.targetAttributeName] = v;
  }
  foreach (im; c.identifiers) {
    auto v = transformValue(source.get(im.sourceAttributeName, ""), im.transformationType, "").strip;
    if (v.length && m.values.get(im.ruleAttributeName, "").length == 0)
      m.values[im.ruleAttributeName] = v;
  }
  if (m.values.get("fullName", "").length == 0) {
    auto full = [m.values.get("firstName", ""), m.values.get("lastName", "")].filter!(s => s.length).join(" ");
    if (full.length)
      m.values["fullName"] = full; // derived: name rules compare full names
  }
  if (m.values.length && m.values.get("externalId", "").length == 0 && r.externalId.length)
    m.values["externalId"] = r.externalId;
  m.recency = c.timestampField.length ? parseRecordTime(source.get(c.timestampField, ""), c.timestampFormat) : 0;
  if (m.recency == 0)
    m.recency = r.createdAt.stdTime;
  return m;
}

/// The comparable form of an identifier value.
string normalizeIdentifier(string attribute, string value) {
  auto v = value.strip.toLower;
  if (attribute == "phone")
    return v.filter!(c => c >= '0' && c <= '9').to!string;
  if (attribute == "email")
    return v;
  return v.split.join(" ");
}

/// Similarity of two texts in percent (100 = equal).
int similarityPercent(string a, string b) @trusted {
  if (a == b)
    return 100;
  auto longest = max(a.walkLength, b.walkLength);
  if (longest == 0)
    return 100;
  return cast(int)((longest - levenshteinDistance(a, b)) * 100 / longest);
}

/// The key of a record for a rule: the normalized identifiers ("" if one is missing).
string ruleKey(const MappedRecord r, const UnificationRule rule) {
  string[] parts;
  foreach (a; rule.identifierAttributes) {
    auto v = normalizeIdentifier(a, r.values.get(a, ""));
    if (v.length == 0)
      return "";
    parts ~= v;
  }
  return parts.join("\x1f");
}

/// A stable profile id for the best record of a group.
string profileIdOf(string recordId) @trusted {
  import std.digest.sha : sha1Of;
  import std.digest : toHexString, LetterCase;

  return "p" ~ toHexString!(LetterCase.lower)(sha1Of(recordId))[0 .. 15].idup;
}

UnificationResult unify(MappedRecord[] records, const UnificationRule[] rules) @trusted {
  UnificationResult result;
  result.totalInputRecords = cast(int) records.length;
  MappedRecord[] items;
  foreach (r; records)
    if (r.values.length)
      items ~= r;
    else
      result.failedRecords++;
  result.processedRecords = cast(int) items.length;
  auto n = items.length;

  // union-find with the guarded identifiers of every group
  auto parent = iota(n).array;
  auto guardRules = rules.filter!(r => r.preventMerge || r.unique_).array;
  auto guards = new bool[string][][](n, guardRules.length);
  foreach (i, r; items)
    foreach (g, rule; guardRules) {
      auto key = ruleKey(r, rule);
      if (key.length)
        guards[i][g][key] = true;
    }

  size_t find(size_t i) {
    while (parent[i] != i) {
      parent[i] = parent[parent[i]];
      i = parent[i];
    }
    return i;
  }

  bool conflicts(size_t a, size_t b) {
    foreach (g; 0 .. guardRules.length) {
      auto x = guards[a][g], y = guards[b][g];
      if (x.length == 0 || y.length == 0)
        continue;
      if (!x.byKey.any!(k => (k in y) !is null))
        return true; // different identifiers
      if (guardRules[g].unique_ && (x.length > 1 || y.length > 1 || x.byKey.front != y.byKey.front))
        return true;
    }
    return false;
  }

  void merge(size_t a, size_t b) {
    auto ra = find(a), rb = find(b);
    if (ra == rb)
      return;
    if (conflicts(ra, rb)) {
      result.preventedMerges++;
      return;
    }
    if (rb < ra)
      swap(ra, rb);
    parent[rb] = ra;
    foreach (g; 0 .. guardRules.length)
      foreach (k; guards[rb][g].byKey)
        guards[ra][g][k] = true;
    result.matches++;
  }

  foreach (rule; rules) {
    if (!rule.triggerMerge)
      continue;
    auto ruleId = rule.id.value;
    size_t[][string] byKey;
    string[] keys;
    foreach (i, r; items) {
      if (r.disabledRules.canFind(ruleId))
        continue;
      auto key = ruleKey(r, rule);
      if (key.length == 0)
        continue;
      if (key !in byKey)
        keys ~= key;
      byKey[key] ~= i;
    }
    // equal keys always match
    foreach (key; keys)
      foreach (i; byKey[key][1 .. $])
        merge(byKey[key][0], i);
    if (rule.model != UnificationModel.probabilistic)
      continue;
    // similar keys within a block of the same first character
    string[][dchar] blocks;
    foreach (key; keys)
      blocks[key.front] ~= key;
    foreach (block; blocks.byValue) {
      if (block.length > maxProbabilisticBlock)
        continue;
      foreach (x; 0 .. block.length)
        foreach (y; x + 1 .. block.length)
          if (similarityPercent(block[x], block[y]) >= rule.matchThreshold)
            merge(byKey[block[x]][0], byKey[block[y]][0]);
    }
    result.log ~= "rule " ~ rule.name ~ ": " ~ keys.length.to!string ~ " identifiers";
  }

  // groups → profiles (survivorship)
  size_t[][size_t] groups;
  size_t[] roots;
  foreach (i; 0 .. n) {
    auto r = find(i);
    if (r !in groups)
      roots ~= r;
    groups[r] ~= i;
  }
  foreach (root; roots) {
    auto members = groups[root].map!(i => items[i]).array;
    members.sort!((a, b) => a.rank != b.rank ? a.rank < b.rank : a.recency != b.recency ? a.recency > b.recency : a.id < b.id);
    CustomerProfile p;
    p.id = CustomerProfileId(profileIdOf(members[0].id));
    foreach (attribute; profileAttributes)
      foreach (m; members)
        if (m.values.get(attribute, "").length) {
          p.set(attribute, m.values[attribute]);
          break;
        }
    if (p.fullName.length == 0)
      p.fullName = [p.firstName, p.lastName].filter!(s => s.length).join(" ");
    foreach (m; members) {
      if (!p.sourceProductIds.canFind(m.productId))
        p.sourceProductIds ~= m.productId;
      p.sourceRecordIds ~= m.id;
    }
    p.sourceProductIds.sort();
    p.mergedRecords = cast(int) members.length;
    if (members.length > 1)
      result.mergedProfiles++;
    result.profiles ~= p;
  }
  result.log ~= format("%d records, %d processed, %d failed → %d profiles (%d merged), %d matches, %d merges prevented",
    result.totalInputRecords, result.processedRecords, result.failedRecords, result.profiles.length,
    result.mergedProfiles, result.matches, result.preventedMerges);
  return result;
}

///
unittest {
  assert(parseRecordTime("1700000000", TimestampFormat.unixSeconds) == parseRecordTime("1700000000000", TimestampFormat.unixMillis));
  assert(parseRecordTime("/Date(1700000000000)/", TimestampFormat.microsoftJson) == parseRecordTime("1700000000", TimestampFormat.unixSeconds));
  assert(parseRecordTime("2026-12-23", TimestampFormat.iso) < parseRecordTime("2026-12-23T10:00:00Z", TimestampFormat.iso));
  assert(parseRecordTime("garbage", TimestampFormat.iso) == 0);
  assert(normalizeIdentifier("phone", "+49 (30) 123") == "4930123" && normalizeIdentifier("city", " New   York ") == "new york");
  assert(similarityPercent("meier", "meyer") == 80 && similarityPercent("", "") == 100);
}

///
unittest {
  // two sources: CRM (high) and shop (low); rules: e-mail merges, phone fuzzy, tax id prevents
  DataSourceConfig crm, shop;
  crm.id = DataSourceConfigId("crm");
  crm.qualityRank = QualityRank.high;
  shop.id = DataSourceConfigId("shop");
  shop.qualityRank = QualityRank.low;
  shop.timestampField = "ts";
  shop.timestampFormat = TimestampFormat.unixSeconds;
  AttributeMapping mail, first, last, street, no, mobile;
  mail.sourceAttributeName = "Mail";
  mail.targetAttributeName = "email";
  mail.transformation = TransformationType.lower;
  first.sourceAttributeName = "First";
  first.targetAttributeName = "firstName";
  last.sourceAttributeName = "Last";
  last.targetAttributeName = "lastName";
  street.sourceAttributeName = "Street";
  street.targetAttributeName = "street";
  no.sourceAttributeName = "No";
  no.targetAttributeName = "street";
  no.sortOrder = 1;
  mobile.sourceAttributeName = "Mobile";
  mobile.targetAttributeName = "phone";
  auto maps = [mail, first, last, street, no, mobile];
  SourceRecord rec(string id, string product, string attributes) {
    SourceRecord r;
    r.id = SourceRecordId(id);
    r.dataProductId = DataProductId(product);
    r.attributes = attributes;
    return r;
  }

  MappedRecord[] records = [
    mapRecord(rec("a", "crm", `{"Mail":"Ada@Example.com","First":"Ada","Last":"Lovelace","Street":"Main St","No":"1"}`), crm, maps),
    mapRecord(rec("b", "shop", `{"Mail":"ada@example.com","First":"A.","Mobile":"+44 20 1234","ts":1700000000}`), shop, maps),
    mapRecord(rec("c", "shop", `{"Mail":"bob@example.com","First":"Bob","Mobile":"44 20 1234"}`), shop, maps),
    mapRecord(rec("d", "shop", `{"Mail":"eve@example.com","First":"Eve","Mobile":"+1 555 0100"}`), shop, maps),
    mapRecord(rec("e", "shop", `not json`), shop, maps)
  ];
  assert(records[0].values["street"] == "Main St 1" && records[0].values["email"] == "ada@example.com");
  assert(records[1].recency == parseRecordTime("1700000000", TimestampFormat.unixSeconds));

  UnificationRule byMail, byPhone, byName;
  byMail.id = UnificationRuleId("mail");
  byMail.name = "E-mail";
  byMail.priority = 1;
  byMail.identifierAttributes = ["email"];
  byPhone.id = UnificationRuleId("phone");
  byPhone.name = "Phone";
  byPhone.priority = 2;
  byPhone.identifierAttributes = ["phone"];
  auto result = unify(records.dup, [byMail, byPhone]);
  assert(result.totalInputRecords == 5 && result.failedRecords == 1 && result.processedRecords == 4);
  assert(result.profiles.length == 2 && result.mergedProfiles == 1, result.log.to!string);
  auto ada = result.profiles[0];
  assert(ada.firstName == "Ada" && ada.phone == "+44 20 1234" && ada.mergedRecords == 3, "high rank survives, gaps are filled");
  assert(ada.sourceProductIds == ["crm", "shop"] && ada.fullName == "Ada Lovelace");

  // e-mail is unique: Bob (other e-mail) cannot join Ada through the phone
  byMail.unique_ = true;
  result = unify(records.dup, [byMail, byPhone]);
  assert(result.profiles.length == 3 && result.preventedMerges == 1, result.log.to!string);

  // probabilistic names
  byName.id = UnificationRuleId("name");
  byName.name = "Name";
  byName.model = UnificationModel.probabilistic;
  byName.matchThreshold = 60;
  byName.identifierAttributes = ["firstName"];
  result = unify([records[2], records[3]], [byName]);
  assert(result.profiles.length == 2, "Bob and Eve are not similar");
  assert(profileIdOf("a") == profileIdOf("a") && profileIdOf("a").length == 16);
}
