/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive).
module uim.platform.responsibility.domain.enumerations.responsibility;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// How a rule finds the agents (see domain.services.determination):
enum RuleType : string {
  directAssignment = "directAssignment", /// the listed agents (users) of the rule
  teamBased = "teamBased", /// the members of the rule's team (roles, functions)
  businessRule = "businessRule", /// like teamBased (or the listed agents), only if the expression matches the object
  hierarchical = "hierarchical" /// the team's members, else the members of the parent teams (escalation)
}

/// Only active rules are evaluated; drafts can be simulated by name only.
enum RuleStatus : string {
  active = "active",
  inactive = "inactive",
  draft = "draft"
}

enum TeamStatus : string {
  active = "active",
  inactive = "inactive",
  archived = "archived"
}

/// RACI role of a team member.
enum MemberRole : string {
  responsible = "responsible",
  accountable = "accountable",
  consulted = "consulted",
  informed = "informed"
}

enum FunctionStatus : string {
  active = "active",
  inactive = "inactive"
}

enum ContextStatus : string {
  active = "active",
  inactive = "inactive"
}

enum DefinitionStatus : string {
  active = "active",
  inactive = "inactive"
}

/// Where a team or a definition applies. A regional / site definition applies
/// to objects whose attribute "region" / "site" equals its scope value.
enum AssignmentScope : string {
  global_ = "global",
  regional = "regional",
  site = "site"
}

enum DeterminationStatus : string {
  success = "success", /// at least one agent
  noAgentFound = "noAgentFound", /// valid request, nobody responsible
  error_ = "error" /// the request could not be evaluated (unknown or inactive context, …)
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens
  administration = "administration", /// users, roles, log purge
  organization = "organization", /// categories, team types, teams, members, functions
  configuration = "configuration", /// contexts, rules, definitions
  determination = "determination", /// agent determinations
  system = "system" /// start, demo content, housekeeping
}

/// The RACI roles that are responsible by default (rules without roles).
enum MemberRole[] defaultAgentRoles = [MemberRole.responsible, MemberRole.accountable];

/// Attribute names that select regional and site definitions.
enum string regionAttribute = "region";
enum string siteAttribute = "site";
