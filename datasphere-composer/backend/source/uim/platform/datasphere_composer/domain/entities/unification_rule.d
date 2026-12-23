/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A unification rule: which profile attributes identify a customer. Rules
/// are evaluated by priority (lower first). A matching rule either merges
/// records into one profile (triggerMerge) or keeps them apart when the
/// values differ (preventMerge); unique identifiers allow only one value
/// per profile.
module uim.platform.datasphere_composer.domain.entities.unification_rule;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

enum size_t maxIdentifierAttributes = 5;

struct UnificationRule {
  mixin TenantEntity!UnificationRuleId;

  string name;
  string description;
  int priority = 100; /// lower is evaluated first
  UnificationModel model = UnificationModel.deterministic;
  string[] identifierAttributes; /// profile attributes
  bool unique_; /// the identifier has one value per profile
  bool triggerMerge = true;
  bool preventMerge;
  bool active = true;
  int matchThreshold = 90; /// probabilistic: minimum similarity in percent

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireRange(priority, 1, 9999, "priority");
    requireRange(matchThreshold, 50, 100, "matchThreshold");
    if (identifierAttributes.length == 0)
      throw ComposerException.invalid("error.ruleAttributes");
    if (identifierAttributes.length > maxIdentifierAttributes)
      throw ComposerException.invalid("error.ruleAttributesMax", maxIdentifierAttributes.to!string);
    foreach (a; identifierAttributes)
      if (!isProfileAttribute(a))
        throw ComposerException.invalid("error.invalidValue", "@field.identifierAttributes", a, profileAttributes.join(", "));
    if (triggerMerge && preventMerge)
      throw ComposerException.invalid("error.mergeConflict");
  }
}

///
unittest {
  UnificationRule r;
  r.name = "E-mail";
  assert(failsWith(ComposerErrorKind.invalid, () { r.validate(); }));
  r.identifierAttributes = ["email"];
  r.validate();
  r.preventMerge = true;
  assert(failsWith(ComposerErrorKind.invalid, () { r.validate(); }));
  r.triggerMerge = false;
  r.identifierAttributes = ["salary"];
  assert(failsWith(ComposerErrorKind.invalid, () { r.validate(); }));
}
