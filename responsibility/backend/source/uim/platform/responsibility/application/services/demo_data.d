/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant: a small finance, procurement and IT
/// organization (categories, team types, a team hierarchy, members with
/// RACI roles and functions), three contexts (purchase order approval,
/// supplier invoice verification, IT incidents) with business, team based,
/// hierarchical and direct rules, regional and site definitions, and a few
/// logged determinations — created through the driving ports, so every
/// business rule applies.
module uim.platform.responsibility.application.services.demo_data;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(RspPorts ports, TenantId t, UserId actor) {
  auto system = Caller.system(actor.value);
  if (ports.teams.list(t, system).length > 0 || ports.contexts.list(t, system).length > 0)
    throw RspException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;

  // ── organization ────────────────────────────────────────────────────────
  void category(string id, string name, string code) {
    ports.categories.create(createCommand(t, system, id, CategoryInput(name, name ~ " teams", code)));
    r.categories++;
  }

  category("finance", "Finance", "FIN");
  category("procurement", "Procurement", "PROC");
  category("it", "IT", "IT");

  void teamType(string id, string name, string code, string category) {
    ports.teamTypes.create(createCommand(t, system, id, TeamTypeInput(name, "", code, category)));
    r.teamTypes++;
  }

  teamType("cost-center-team", "Cost-center team", "CCT", "finance");
  teamType("purchasing-group", "Purchasing group", "PGRP", "procurement");
  teamType("it-support", "IT support group", "ITSUP", "it");

  void function_(string id, string name, string code) {
    ports.functions.create(createCommand(t, system, id, FunctionInput(name, "", code)));
    r.functions++;
  }

  function_("approver", "Approver", "APPR");
  function_("reviewer", "Reviewer", "REVW");
  function_("buyer", "Buyer", "BUY");
  function_("dispatcher", "Dispatcher", "DISP");

  void team(string id, string name, string type, string parent, string scope_, string scopeValue, string email) {
    TeamInput i;
    i.name = name;
    i.description = name;
    i.teamTypeId = type;
    i.parentTeamId = parent;
    i.scope_ = scope_;
    i.scopeValue = scopeValue;
    i.email = email;
    ports.teams.create(createCommand(t, system, id, i));
    r.teams++;
  }

  team("cfo-office", "CFO Office", "cost-center-team", "", "global", "", "cfo-office@example.com");
  team("finance", "Finance Controlling", "cost-center-team", "cfo-office", "global", "", "controlling@example.com");
  team("ap", "Accounts Payable", "cost-center-team", "finance", "global", "", "ap@example.com");
  team("ap-emea", "Accounts Payable EMEA", "cost-center-team", "ap", "regional", "EMEA", "ap-emea@example.com");
  team("buyers-emea", "Buyers EMEA", "purchasing-group", "", "regional", "EMEA", "buyers-emea@example.com");
  team("buyers-apj", "Buyers APJ", "purchasing-group", "", "regional", "APJ", "buyers-apj@example.com");
  team("service-desk", "IT Service Desk Walldorf", "it-support", "", "site", "Walldorf", "servicedesk@example.com");

  void member(string team, string user, string name, string role, string function_, string validTo = "") {
    MemberInput i;
    i.teamId = team;
    i.userId = user;
    i.displayName = name;
    i.email = user;
    i.role = role;
    i.functionId = function_;
    i.validTo = validTo;
    ports.members.create(createCommand(t, system, "", i));
    r.members++;
  }

  member("cfo-office", "clara.cfo@example.com", "Clara Cfo", "accountable", "approver");
  member("finance", "frank.fin@example.com", "Frank Fin", "responsible", "reviewer");
  member("ap", "ada.ap@example.com", "Ada Ap", "responsible", "approver");
  member("ap", "ben.ap@example.com", "Ben Ap", "consulted", "reviewer");
  member("ap-emea", "emil.emea@example.com", "Emil Emea", "informed", "reviewer");
  member("buyers-emea", "berta.buyer@example.com", "Berta Buyer", "responsible", "buyer");
  member("buyers-emea", "anton.approver@example.com", "Anton Approver", "accountable", "approver");
  member("buyers-apj", "yuki.buyer@example.com", "Yuki Buyer", "responsible", "buyer");
  member("buyers-apj", "old.buyer@example.com", "Old Buyer", "responsible", "buyer", "2025-12-31");
  member("service-desk", "dora.desk@example.com", "Dora Desk", "responsible", "dispatcher");
  member("service-desk", "ivan.it@example.com", "Ivan IT", "informed", "");

  // ── responsibilities ────────────────────────────────────────────────────
  void context(string id, string name, string objectType, string namespace_) {
    ports.contexts.create(createCommand(t, system, id, ContextInput(name, name, objectType, namespace_)));
    r.contexts++;
  }

  context("po-approval", "Purchase order approval", "sap.mm.PurchaseOrder", "com.sap.procurement");
  context("invoice-verification", "Supplier invoice verification", "sap.fi.SupplierInvoice", "com.sap.finance");
  context("it-incident", "IT incident dispatching", "sap.it.Incident", "com.sap.it");

  void rule(string id, string context, string name, string type, int priority, string team, string[] agents,
    string expression, string[] functions = null, string[] roles = null, int maxLevels = 3) {
    RuleInput i;
    i.contextId = context;
    i.name = name;
    i.ruleType = type;
    i.priority = priority;
    i.teamId = team;
    i.agents = agents;
    i.expression = expression;
    i.functionIds = functions;
    i.roles = roles;
    i.maxLevels = maxLevels;
    ports.rules.create(createCommand(t, system, id, i));
    r.rules++;
  }

  rule("po-large", "po-approval", "Large orders: CFO office", "businessRule", 10, "cfo-office", null,
    "amount > 100000");
  rule("po-buyers-emea", "po-approval", "EMEA buyers", "teamBased", 50, "buyers-emea", null, "", null, null);
  rule("po-buyers-apj", "po-approval", "APJ buyers", "teamBased", 50, "buyers-apj", null, "");
  rule("po-fallback", "po-approval", "Procurement lead", "directAssignment", 900, "", ["procurement.lead@example.com"],
    "");
  rule("invoice-ap", "invoice-verification", "Accounts payable approvers", "hierarchical", 50, "ap-emea", null, "",
    ["approver"], null, 2);
  rule("incident-desk", "it-incident", "Service desk dispatchers", "teamBased", 50, "service-desk", null, "", null,
    ["responsible"]);

  void definition(string id, string context, string name, string rule, string team, string scope_, string scopeValue,
    string validFrom = "") {
    DefinitionInput i;
    i.contextId = context;
    i.name = name;
    i.ruleId = rule;
    i.teamId = team;
    i.scope_ = scope_;
    i.scopeValue = scopeValue;
    i.validFrom = validFrom;
    ports.definitions.create(createCommand(t, system, id, i));
    r.definitions++;
  }

  definition("po-emea", "po-approval", "EMEA purchase orders", "po-buyers-emea", "", "regional", "EMEA", "2026-01-01");
  definition("po-apj", "po-approval", "APJ purchase orders", "po-buyers-apj", "", "regional", "APJ", "2026-01-01");
  definition("incident-walldorf", "it-incident", "Incidents in Walldorf", "incident-desk", "", "site", "Walldorf");

  // ── a few determinations for the log ────────────────────────────────────
  void determine(string context, string objectId, string attributes) {
    DetermineRequest d;
    d.tenantId = t;
    d.caller = system;
    d.contextId = context;
    d.objectId = objectId;
    d.callerApp = "demo";
    d.attributes = attributes;
    ports.determination.determine(d);
    r.determinations++;
  }

  determine("po-approval", "4500000123", `{"amount": 250000, "region": "EMEA", "companyCode": "1000"}`);
  determine("po-approval", "4500000124", `{"amount": 8000, "region": "EMEA", "companyCode": "1000"}`);
  determine("po-approval", "4500000125", `{"amount": 12000, "region": "AMER", "companyCode": "3000"}`);
  determine("invoice-verification", "5105600001", `{"amount": 1200, "region": "EMEA"}`);
  determine("it-incident", "INC-0815", `{"site": "Berlin", "priority": "high"}`);
  return r;
}
