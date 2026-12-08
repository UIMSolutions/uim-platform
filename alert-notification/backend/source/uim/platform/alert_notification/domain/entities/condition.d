/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A condition: a filter on one property of an event (event type,
/// category, severity, subject, body, region, the affected resource or a
/// tag), a predicate and a value. Subscriptions combine conditions:
/// mandatory ones must all match; the others match if, per property, at
/// least one of them matches (OR within a property, AND across properties,
/// as in SAP Alert Notification). See domain.services.matching.
module uim.platform.alert_notification.domain.entities.condition;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

struct Condition {
  mixin TenantEntity!ConditionId;

  string name; /// unique per tenant
  string description;
  PropertyKey propertyKey = PropertyKey.eventType;
  string tagKey; /// the tag of propertyKey "tag" ("team")
  Predicate predicate = Predicate.equals;
  string propertyValue; /// compared value (not for exists / notExists)
  bool mandatory; /// must match, whatever the other conditions say
  string[] labels;

  /// The group of the condition in a subscription: the property, a tag by its key.
  string groupKey() const {
    return propertyKey == PropertyKey.tag ? "tag:" ~ tagKey : cast(string) propertyKey;
  }

  void validate() const {
    requireId(id.value, "conditionId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    if (propertyKey == PropertyKey.tag)
      requireTagKey(tagKey);
    else if (tagKey.length)
      throw AnsException.invalid("error.tagKeyOnlyForTags");
    if (needsValue(predicate) && propertyValue.length == 0)
      throw AnsException.invalid("error.required", "@field.propertyValue");
    requireMaxLength(propertyValue, 500, "propertyValue");
    if (propertyKey == PropertyKey.severity && needsValue(predicate))
      parseDomainEnum!EventSeverity(propertyValue, "propertyValue");
    if (propertyKey == PropertyKey.category && needsValue(predicate)
      && (predicate == Predicate.equals || predicate == Predicate.notEquals))
      parseDomainEnum!EventCategory(propertyValue, "propertyValue");
    requireLabels(labels);
  }
}

/// At most 20 labels of 1-64 characters.
void requireLabels(const string[] labels) {
  if (labels.length > 20)
    throw AnsException.invalid("error.tooManyLabels", "20");
  foreach (l; labels)
    requireMaxLength(l, 64, "labels");
}

///
unittest {
  Condition c;
  c.id = ConditionId("c1");
  c.name = "Critical";
  assert(failsWith(AnsErrorKind.invalid, () { c.validate(); }), "value required");
  c.propertyKey = PropertyKey.severity;
  c.propertyValue = "loud";
  assert(failsWith(AnsErrorKind.invalid, () { c.validate(); }), "a severity");
  c.propertyValue = "error";
  c.predicate = Predicate.greaterThan;
  c.validate();
  c.propertyKey = PropertyKey.tag;
  assert(failsWith(AnsErrorKind.invalid, () { c.validate(); }), "tag key required");
  c.tagKey = "team";
  c.predicate = Predicate.exists;
  c.propertyValue = "";
  c.validate();
  assert(c.groupKey == "tag:team");
  c.propertyKey = PropertyKey.region;
  assert(failsWith(AnsErrorKind.invalid, () { c.validate(); }), "tag key only for tags");
}
