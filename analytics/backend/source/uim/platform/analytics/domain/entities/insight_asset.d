/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An insight asset: a story, dashboard, data model, planning view or
/// dataset on a data connection, described by its dimensions and measures.
/// Lifecycle: draft → published (Publish scope; the connection must be
/// active, stories, dashboards, models and planning views need a measure)
/// → draft (unpublish); draft or published → archived → draft (restore).
/// Every publication increases the version.
module uim.platform.analytics.domain.entities.insight_asset;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

enum size_t maxLabels = 100;

struct InsightAsset {
  mixin TenantEntity!AssetId;

  string name;
  string description;
  AssetKind kind = AssetKind.story;
  AssetStatus status = AssetStatus.draft;
  AssetVisibility visibility = AssetVisibility.team;
  ConnectionId connectionId; /// optional: "" for assets without a source
  string sourceSystem; /// copied from the connection (or given)
  string folder; /// "/Finance/Reporting"
  string[] dimensions;
  string[] measures;
  string[] tags;
  long version_; /// number of publications
  long publishedAt; /// std time of the last publication
  UserId publishedBy;

  bool isPublished() const {
    return status == AssetStatus.published;
  }

  /// Visible to a user: published team/public assets to everybody, the rest to its creator.
  bool visibleTo(UserId user, bool administrator) const {
    if (administrator || createdBy == user)
      return true;
    return status == AssetStatus.published && visibility != AssetVisibility.private_;
  }

  /// Kinds that show figures need at least one measure to be published.
  bool needsMeasures() const {
    return kind != AssetKind.dataset;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireMaxLength(sourceSystem, 100, "sourceSystem");
    requireFolder(folder);
    requireLabels(dimensions, "dimensions");
    requireLabels(measures, "measures");
    requireLabels(tags, "tags");
  }

  private static void requireLabels(const string[] labels, string field) {
    if (normalizeLabels(labels, field, maxLabels).length != labels.length)
      throw AnalyticsException.invalid("error.duplicateLabels", "@field." ~ field);
  }
}

/// "" or "/Segment/Segment" (printable, no "//", at most 300 characters).
void requireFolder(string folder) {
  if (folder.length == 0)
    return;
  requireMaxLength(folder, 300, "folder");
  if (folder[0] != '/' || folder.canFind("//") || folder.any!(c => c < ' ') || (folder.length > 1 && folder[$ - 1] == '/'))
    throw AnalyticsException.invalid("error.invalidFolder", folder);
}

///
unittest {
  InsightAsset a;
  a.name = "Revenue Pulse Q2";
  a.dimensions = ["region", "segment"];
  a.measures = ["revenue"];
  a.validate();
  a.dimensions = ["region", "region"];
  assert(failsWith(AnalyticsErrorKind.invalid, () { a.validate(); }));
  a.dimensions = [];
  a.folder = "Finance";
  assert(failsWith(AnalyticsErrorKind.invalid, () { a.validate(); }));
  a.folder = "/Finance/Reporting";
  a.validate();
  a.createdBy = UserId("ada");
  assert(a.visibleTo(UserId("ada"), false) && !a.visibleTo(UserId("bob"), false), "drafts are private");
  a.status = AssetStatus.published;
  assert(a.visibleTo(UserId("bob"), false));
  a.visibility = AssetVisibility.private_;
  assert(!a.visibleTo(UserId("bob"), false) && a.visibleTo(UserId("bob"), true));
}
