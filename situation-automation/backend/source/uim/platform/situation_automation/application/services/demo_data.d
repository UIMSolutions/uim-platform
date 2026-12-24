/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content for an empty tenant: an action catalog, four situation
/// templates (procurement, logistics, finance, quality) with automation
/// rules, and situations in every interesting state — resolved
/// automatically, open, assigned and in progress, escalated, resolved by
/// hand with an action, dismissed — plus a draft template.
module uim.platform.situation_automation.application.services.demo_data;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(SituationAutomationPorts ports, TenantId t, UserId actor, long now = 0) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.templates.list(t, system).length > 0)
    throw SituationAutomationException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;
  auto expert = Caller.system("alex.automation");
  auto processor = Caller.system("paula.processor");

  void action(string id, string name, string type, string target, string parameters, string description) {
    ActionInput i;
    i.name = name;
    i.actionType = type;
    i.target = target;
    i.parameters = parameters;
    i.description = description;
    ports.actions.create(createCommand(t, expert, id, i));
    r.actions++;
  }

  void template_(string id, string name, string category, string severity, string entityType, string source,
    int hours, string description, string[] labels, bool activate = true) {
    TemplateInput i;
    i.name = name;
    i.category = category;
    i.severity = severity;
    i.entityType = entityType;
    i.sourceSystem = source;
    i.resolutionHours = hours;
    i.description = description;
    i.labels = labels;
    ports.templates.create(createCommand(t, expert, id, i));
    if (activate)
      ports.templates.activate(t, SituationTemplateId(id), expert);
    r.templates++;
  }

  void rule(string id, string templateId, string actionId, string name, string field, string op, string value,
    int priority, bool autoResolve, string description) {
    RuleInput i;
    i.situationTemplateId = templateId;
    i.actionId = actionId;
    i.name = name;
    i.conditionField = field;
    i.conditionOperator = op;
    i.conditionValue = value;
    i.priority = priority;
    i.autoResolve = autoResolve;
    i.description = description;
    ports.rules.create(createCommand(t, expert, id, i));
    r.rules++;
  }

  void situation(string id, string templateId, string name, string entityId, string context, string severity = "",
    string description = "") {
    SituationInput i;
    i.situationTemplateId = templateId;
    i.name = name;
    i.entityId = entityId;
    i.contextData = context;
    i.severity = severity;
    i.description = description;
    ports.situations.create(createCommand(t, Caller.system("s4-connector"), id, i));
    r.situations++;
  }

  // ── action catalog ──────────────────────────────────────────────────────
  action("notify-purchasing", "Notify purchasing", "email", "purchasing@example.com",
    `{"template": "late-delivery"}`, "E-mail to the purchasing team with the facts of the situation");
  action("update-delivery-date", "Update delivery date", "apiCall",
    "https://s4.example.com/sap/opu/odata4/purchaseorder/update", `{"field": "DeliveryDate"}`,
    "Shift the requested delivery date of the purchase order");
  action("reorder-stock", "Trigger reorder", "workflowTrigger", "wf-reorder-material", `{"mode": "standard"}`,
    "Start the reorder workflow of the material");
  action("dunning-letter", "Send dunning letter", "workflowTrigger", "wf-dunning", `{"level": 1}`,
    "Start the dunning workflow of the receivable");
  action("quality-hold", "Block batch", "dataUpdate", "batch-status", `{"status": "blocked"}`,
    "Block the batch for further use until it is inspected again");
  action("teams-alert", "Alert on-call channel", "webhook", "https://hooks.example.com/teams/on-call", "",
    "Post the situation to the on-call channel");

  // ── templates and rules ─────────────────────────────────────────────────
  template_("late-delivery", "Delayed Purchase Order Delivery", "procurement", "high", "PurchaseOrder", "S4H-100", 48,
    "A supplier confirmed a delivery date after the requested one", ["procurement", "supplier"]);
  rule("small-delay", "late-delivery", "update-delivery-date", "Shift small delays", "delayDays", "lessOrEqual", "2", 10,
    true, "Delays of up to two days only shift the delivery date");
  rule("big-delay", "late-delivery", "notify-purchasing", "Inform purchasing", "delayDays", "greaterThan", "2", 20,
    false, "Purchasing negotiates longer delays with the supplier");

  template_("low-stock", "Stock Below Safety Level", "logistics", "medium", "Material", "S4H-100", 24,
    "The unrestricted stock of a material dropped below its safety stock", ["warehouse"]);
  rule("auto-reorder", "low-stock", "reorder-stock", "Reorder standard materials", "materialGroup", "notEquals",
    "SPECIAL", 10, true, "Standard materials are reordered automatically");

  template_("overdue-invoice", "Overdue Customer Invoice", "financial", "medium", "Invoice", "S4H-100", 120,
    "A customer invoice is past its due date", ["receivables"]);
  rule("first-dunning", "overdue-invoice", "dunning-letter", "First dunning level", "amount", "lessThan", "10000", 10,
    true, "Small amounts get a dunning letter at once");

  template_("quality-failed", "Quality Inspection Failed", "quality", "critical", "InspectionLot", "QM-200", 8,
    "An inspection lot was rejected", ["quality", "production"]);
  rule("block-batch", "quality-failed", "quality-hold", "Block the batch", "", "always", "", 10, false,
    "Every rejected lot blocks its batch");

  template_("contract-expiry", "Contract Expiring", "compliance", "low", "Contract", "ARIBA", 720,
    "A supplier contract ends within 30 days (draft, not active yet)", ["contracts"], false);

  // ── situations ──────────────────────────────────────────────────────────
  situation("po-4500001234", "late-delivery", "PO 4500001234 delivered two days late", "4500001234",
    `{"supplier": "ACME Components", "delayDays": 2, "material": "Bearing 6204"}`); // resolved by rule
  situation("po-4500001301", "late-delivery", "PO 4500001301 delivered nine days late", "4500001301",
    `{"supplier": "Northwind Metals", "delayDays": 9, "material": "Steel sheet 2 mm"}`); // action ran, still open
  ports.situations.assign(t, SituationId("po-4500001301"), "paula.processor", expert);
  ports.situations.changeStatus(t, SituationId("po-4500001301"), "inProgress", "Calling the supplier", processor);
  situation("mat-100-200", "low-stock", "Material 100-200 below safety stock", "100-200",
    `{"materialGroup": "STANDARD", "stock": 40, "safetyStock": 100, "plant": "1010"}`); // reordered by rule
  situation("mat-900-001", "low-stock", "Special alloy 900-001 below safety stock", "900-001",
    `{"materialGroup": "SPECIAL", "stock": 2, "safetyStock": 10, "plant": "1010"}`, "high"); // no rule, open
  situation("inv-90001234", "overdue-invoice", "Invoice 90001234 is 14 days overdue", "90001234",
    `{"customer": "Contoso Retail", "amount": 4200, "currency": "EUR", "daysOverdue": 14}`); // dunned by rule
  situation("inv-90004711", "overdue-invoice", "Invoice 90004711 is 45 days overdue", "90004711",
    `{"customer": "Fabrikam Inc.", "amount": 58000, "currency": "EUR", "daysOverdue": 45}`, "high");
  ports.situations.escalate(t, SituationId("inv-90004711"), "Large amount: credit management decides", processor);
  situation("lot-0100007", "quality-failed", "Inspection lot 0100007 rejected", "0100007",
    `{"batch": "B-2026-117", "defect": "Surface cracks", "plant": "1010"}`); // batch blocked, open & critical
  situation("po-4500001388", "late-delivery", "PO 4500001388 delivered five days late", "4500001388",
    `{"supplier": "ACME Components", "delayDays": 5, "material": "Bearing 6205"}`);
  ports.situations.resolve(ResolveSituationRequest(t, processor, "po-4500001388", "update-delivery-date",
    "Production plan allows the new date"));
  situation("po-4500001399", "late-delivery", "PO 4500001399 delivered one day late", "4500001399",
    `{"supplier": "Contoso Supplies", "delayDays": 1, "material": "Packaging"}`, "low");
  // the second situation of a small delay was resolved by rule; reopen and dismiss to show the history
  ports.situations.changeStatus(t, SituationId("po-4500001399"), "open", "Order was cancelled", processor);
  ports.situations.dismiss(t, SituationId("po-4500001399"), "Purchase order cancelled", processor);
  return r;
}
