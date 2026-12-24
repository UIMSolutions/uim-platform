# Automation rules and the situation lifecycle

The rules the service enforces for situation templates, situations, actions and automation rules. They live in the domain (`domain/entities/`, `domain/enumerations/automation.d`, `domain/services/automation.d`) and in the use cases (`application/usecases/`). REST, OData, the web interface and the CLI all go through the same use cases, so the rules and their messages (English and German) are the same in every channel.

## Values

| Value | Rule |
|---|---|
| Name / title | required, at most 100 characters |
| Description | at most 2,000 characters |
| Category | financial, logistics, procurement, production, sales, humanResources, maintenance, quality, compliance, custom |
| Severity | low < medium < high < critical (the rank is used in comparisons) |
| Target time (`resolutionHours`) | 0–8,760 hours; 0: no due date |
| Context data | empty or a JSON object |
| Action target | apiCall and webhook: an http(s) URL; email: an e-mail address; otherwise free text (workflow, user, object) |
| Action parameters | empty or JSON |
| Rule priority | 0–10,000; lower runs first |

## Situation templates

- A new template is a **draft**. **Activate** makes it active, **deactivate** makes it inactive; activating an active template or deactivating an inactive one is refused.
- Situations can be raised only for **active** templates. Deactivating keeps the open situations, which are still processed.
- A template with open situations (open, in progress, escalated) cannot be deleted. Deleting removes its rules and closed situations.
- The plan of the tenant limits the number of templates.
- Computed: `situations`, `openSituations`, `rules` and `automationPercent` (the share of its situations that rules resolved).

## Situations

- **Raise** (Process): the template must be active. The severity defaults to the template's, `detectedAt` is now and `dueAt` is `detectedAt + resolutionHours`. The template of a situation cannot be changed afterwards.
- Right after the create the **automation** runs (see below).
- Lifecycle:

| From | To |
|---|---|
| open | inProgress, escalated, resolved, dismissed |
| inProgress | open, escalated, resolved, dismissed |
| escalated | inProgress, resolved, dismissed |
| resolved, dismissed | open (reopen) |

- **Assign** sets the processor (empty unassigns); the state stays, set *in progress* with Change State.
- **Resolve** records `resolution = manual`, `resolvedBy` and `resolvedAt`. With an action, the action must be active and is recorded with the situation.
- **Dismiss** records `resolution = dismissed`. **Escalate** is refused for situations that are already escalated.
- **Closed** (resolved, dismissed) situations are read-only. Reopening (change state to open) clears the resolution, the action, the rule and `resolvedAt`.
- Deleting a situation needs Manage; processors close situations instead.
- Computed: `overdue` (open, due date passed), `nextStatuses`, and the names of the template, the action and the rule.

## Automation

1. The active rules of the template are ordered by **priority** (then by name).
2. A rule **matches** when its condition holds on the situation and its action is active:
   - the field is `severity`, `entityId`, `entityType`, `name`, `assignedTo` or a member of the context data (`delayDays`, `materialGroup` …);
   - `always` matches every situation; `isEmpty` / `isNotEmpty` test the field;
   - `equals`, `notEquals`, `contains`, `startsWith` compare text (case-insensitive);
   - `greaterThan`, `lessThan`, `greaterOrEqual`, `lessOrEqual` compare numbers when both sides are numbers, severities by rank, and text otherwise.
3. Only the **first** matching rule runs. Its `executions` grow by one and `lastExecutedAt` is set; the situation records the rule and the action.
4. With **resolve automatically** the situation is resolved (`resolution = automatic`, `resolvedBy = automation`); otherwise it stays open for a processor.
5. **Apply rules** runs steps 1–4 again on an open situation; without a matching rule it reports "No active automation rule … matches".

The audit log gets `automationRule.executed` and `situation.automated`.

## Actions and rules

- An action used by rules cannot be deleted; deactivate it instead (inactive actions are skipped by the automation and cannot be chosen when resolving).
- A comparison (every operator except `always`) needs a condition field.
- The template of a rule cannot be changed afterwards. Active rules count against the plan (`maxRules`).

## Housekeeping

The worker (every `housekeepingIntervalSeconds`, for `workerTenants`) and the action RunHousekeeping:

- escalate open and in-progress situations whose due date has passed ("Target time exceeded");
- remove closed situations older than `situationRetentionDays`;
- remove audit entries older than `logRetentionDays`.

## Notifications

Computed per caller, in the caller's language: escalated situations, overdue situations, critical open situations, situations assigned to the caller, quotas of the plan at 80 % or more, locked users and suspended tenants (administrators), and the changes of other users in the last 24 hours. Each notification leads to its object (template, situation, action, rule, tenant, user, log).
