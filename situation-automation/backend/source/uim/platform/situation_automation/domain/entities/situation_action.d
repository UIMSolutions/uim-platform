/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An action of the catalog: what can be done about a situation — notify
/// someone, send an e-mail, call an API or webhook, start a workflow, update
/// data, request an approval. Processors run actions when they resolve a
/// situation; automation rules run them automatically.
module uim.platform.situation_automation.domain.entities.situation_action;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

struct SituationAction {
  mixin TenantEntity!SituationActionId;

  string name;
  string description;
  ActionType actionType = ActionType.notification;
  string target; /// URL (apiCall, webhook), recipient (email, notification) or workflow / script id
  string parameters; /// JSON object handed to the target
  bool requiresConfirmation; /// processors confirm before it runs
  ActionStatus status = ActionStatus.active;

  bool isActive() const {
    return status == ActionStatus.active;
  }

  /// API calls and webhooks need an http(s) URL.
  bool needsUrl() const {
    return actionType == ActionType.apiCall || actionType == ActionType.webhook;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireMaxLength(target, 1000, "target");
    requireJson(parameters, JsonKind.object, "parameters");
    if (needsUrl && !(target.startsWith("https://") || target.startsWith("http://")))
      throw SituationAutomationException.invalid("error.actionUrl", target, "@actionType." ~ cast(string) actionType);
    if (actionType == ActionType.email && target.length && !target.split(",").all!(a => isValidEmail(a.strip)))
      throw SituationAutomationException.invalid("error.invalidEmail", target);
  }
}

///
unittest {
  SituationAction a;
  a.name = "Notify purchasing";
  a.actionType = ActionType.email;
  a.target = "purchasing@example.com, lead@example.com";
  a.validate();
  a.actionType = ActionType.webhook;
  assert(failsWith(SituationAutomationErrorKind.invalid, () { a.validate(); }), "webhooks need a URL");
  a.target = "https://hooks.example.com/situations";
  a.validate();
  assert(a.isActive && a.needsUrl);
}
