/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// One agent determination: the request (context, object, attributes,
/// calling application), the outcome (status, agents, the rule, definition
/// and team that decided) and its duration. The message is stored as a
/// catalog key with arguments and rendered in the language of the reader.
module uim.platform.responsibility.domain.entities.determination_log;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct DeterminationLog {
  mixin TenantEntity!DeterminationLogId;

  ResponsibilityContextId contextId;
  string objectType;
  string objectId;
  string callerApp;
  string attributes; /// JSON object as text
  DeterminationStatus status = DeterminationStatus.success;
  string[] agents; /// user ids of the determined agents
  string[] agentDetails; /// "user|displayName|email|role|function|team" per agent
  ResponsibilityRuleId ruleId; /// the deciding rule
  ResponsibilityDefinitionId definitionId; /// the deciding definition
  TeamId teamId; /// the team the agents came from
  int evaluatedRules;
  string messageKey;
  string[] messageArgs;
  long durationMicros;

  bool succeeded() const {
    return status == DeterminationStatus.success;
  }
}

///
unittest {
  DeterminationLog l;
  assert(l.succeeded && l.agents.length == 0);
  l.status = DeterminationStatus.noAgentFound;
  assert(!l.succeeded);
}
