/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Pure lifecycle rules of assets and connections: which status changes
/// are allowed, what a publication needs, and the outcome of a connection
/// check (configuration completeness; the platform's connectivity layer
/// reports reachability).
module uim.platform.analytics.domain.services.lifecycle;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

/// The actions of the asset lifecycle.
enum AssetAction : string {
  publish = "publish",
  unpublish = "unpublish",
  archive = "archive",
  restore = "restore"
}

/// The status after the action; throws ruleViolation if the action is not allowed.
AssetStatus nextAssetStatus(AssetStatus current, AssetAction action, string name) {
  final switch (action) {
  case AssetAction.publish:
    if (current == AssetStatus.archived)
      throw AnalyticsException.ruleViolation("rule.publishArchived", name);
    return AssetStatus.published;
  case AssetAction.unpublish:
    if (current != AssetStatus.published)
      throw AnalyticsException.ruleViolation("rule.notPublished", name);
    return AssetStatus.draft;
  case AssetAction.archive:
    if (current == AssetStatus.archived)
      throw AnalyticsException.ruleViolation("rule.alreadyArchived", name);
    return AssetStatus.archived;
  case AssetAction.restore:
    if (current != AssetStatus.archived)
      throw AnalyticsException.ruleViolation("rule.notArchived", name);
    return AssetStatus.draft;
  }
}

/// Can the asset be published on the connection (connection.isNull: none)?
void requirePublishable(const InsightAsset a, const DataConnection connection) {
  if (a.needsMeasures && a.measures.length == 0)
    throw AnalyticsException.ruleViolation("rule.assetWithoutMeasures", a.name);
  if (!connection.isNull && !connection.usable)
    throw AnalyticsException.ruleViolation("rule.connectionNotUsable", a.name, connection.name);
}

/// The result of checking a connection: "" if the configuration is complete,
/// otherwise the stored message (encodeMessage) of the problem.
string checkConnection(const DataConnection c) {
  if (c.status == ConnectionStatus.inactive)
    return encodeMessage("check.inactive", c.name);
  if (isRemote(c.connectionType) && c.url.strip.length == 0)
    return encodeMessage("check.noAddress", c.name);
  if ((c.authentication == AuthenticationType.basic || c.authentication == AuthenticationType.oauth2)
    && c.technicalUser.strip.length == 0)
    return encodeMessage("check.noCredential", c.name);
  if (c.connectionType == ConnectionType.sql && !isJdbcUrl(c.url))
    return encodeMessage("check.jdbcUrl", c.name);
  return "";
}

///
unittest {
  assert(nextAssetStatus(AssetStatus.draft, AssetAction.publish, "a") == AssetStatus.published);
  assert(nextAssetStatus(AssetStatus.published, AssetAction.publish, "a") == AssetStatus.published, "republish");
  assert(nextAssetStatus(AssetStatus.published, AssetAction.unpublish, "a") == AssetStatus.draft);
  assert(nextAssetStatus(AssetStatus.published, AssetAction.archive, "a") == AssetStatus.archived);
  assert(nextAssetStatus(AssetStatus.archived, AssetAction.restore, "a") == AssetStatus.draft);
  assert(failsWith(AnalyticsErrorKind.ruleViolation, () { nextAssetStatus(AssetStatus.archived, AssetAction.publish, "a"); }));
  assert(failsWith(AnalyticsErrorKind.ruleViolation, () { nextAssetStatus(AssetStatus.draft, AssetAction.unpublish, "a"); }));

  InsightAsset a;
  a.name = "Story";
  DataConnection none;
  assert(failsWith(AnalyticsErrorKind.ruleViolation, () { requirePublishable(a, none); }));
  a.measures = ["revenue"];
  requirePublishable(a, none);
  DataConnection c;
  c.id = ConnectionId("c");
  c.name = "HANA";
  c.status = ConnectionStatus.error;
  assert(failsWith(AnalyticsErrorKind.ruleViolation, () { requirePublishable(a, c); }));

  c.status = ConnectionStatus.active;
  c.connectionType = ConnectionType.sql;
  c.url = "https://db";
  assert(checkConnection(c).startsWith("check.jdbcUrl"));
  c.url = "jdbc:postgresql://db/x";
  assert(checkConnection(c) == "");
}
