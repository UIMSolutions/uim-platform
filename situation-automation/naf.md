# NAF v4 Architecture Description — Situation Automation Service

| | |
|---|---|
| Architecture | UIM Situation Automation Service 3.0 |
| Scope | situation templates, situations and their processing, automation rules and actions, identity and access, multi tenancy |
| Status | implemented (backend, Fiori UI, web interface, approuter, MTA) |

## 1. NAF v4 Grid Mapping

| NAF v4 viewpoint | Section |
|---|---|
| C1 Capability Taxonomy, C2 Enterprise Vision | 2 |
| S1 Service Taxonomy, S3 Service Interfaces | 3 |
| L2 Logical Scenario, L4 Logical Activities | 4 |
| Lr Lines / logical resources | 5 |
| P2 Resource Structure | 6 |
| L7 Information Model | 7 |
| Ar Architecture Rationale | 8 |

## 2. Capability View

### C1 – Capability Taxonomy

```
Situation Automation
├── C1.1 Situation Modelling
│   ├── situation templates (category, default severity, business object type, source system, target time, labels)
│   └── lifecycle of templates: draft → active ↔ inactive
├── C1.2 Situation Handling
│   ├── raise situations of active templates with context data (JSON)
│   ├── assign, resolve (optionally with an action), escalate, dismiss, reopen
│   ├── due dates from the target time; escalation of overdue situations
│   └── housekeeping of closed situations (retention)
├── C1.3 Automation
│   ├── action catalog (notification, e-mail, API call, webhook, workflow, data update, approval, script)
│   ├── automation rules: condition on a field, priority, action, resolve automatically
│   └── automation rate and rule executions
├── C1.4 Identity and Access
│   ├── built-in login (JWT, PBKDF2, lockout) or SAP BTP XSUAA
│   ├── users, roles, scopes (Read, Process, Manage, Admin), profile, password change
│   └── audit log
├── C1.5 Multi Tenancy
│   ├── tenant registry (onboard, suspend, offboard)
│   └── plans and quotas (situation templates, active rules, users)
└── C1.6 User Assistance
    ├── central search, notifications, key figures
    ├── help per page
    └── language (en/de), theme, density, start page
```

### C2 – Enterprise Vision

- **Goal**: business situations do not go unnoticed. Recurring ones are resolved by rules without a human; the rest reach the right processor in time, and everyone sees how much is automated.
- **Principles**: the domain is free of frameworks; REST, OData, web interface and CLI share one model and the same use cases; every message is localized; tenants are isolated; every change is audited.
- **Limits**: the service records which action resolved a situation and counts its executions. It does not call the targets of the actions itself; integrations pick up the recorded resolution (audit log, REST) and carry it out.

## 3. Service View

| Service | Interface | Consumers |
|---|---|---|
| S1 Templates | OData `SituationTemplates`, `ActivateTemplate`, `DeactivateTemplate`; REST `/situation-templates` … | Fiori UI, automation experts, CLI |
| S2 Situations | OData `Situations`, `AssignSituation`, `ResolveSituation`, `EscalateSituation`, `DismissSituation`, `SetSituationStatus`, `ApplyRules`; REST `/situations` … | source systems, processors, Fiori UI |
| S3 Automation | OData `AutomationRules`, `SituationActions`; REST `/automation-rules`, `/situation-actions` | automation experts |
| S4 Identity | `/auth/*`, OData `Users`, `Roles`, `LogEntries` | Fiori UI, administrators |
| S5 Tenancy | OData `Tenants` (provider tenant) | provider administrators |
| S6 Assistance | REST `/notifications`, `/search`, `/statistics`, `/capabilities` | shell header, dashboards |
| S7 Operations | `/health`, `RunHousekeeping`, `PurgeLogs`, housekeeping worker | platform, operators |

### Service Definitions

| Service | Input | Output | Rules |
|---|---|---|---|
| Create template | name, category, severity, target time | template `draft` | Manage; template quota |
| Activate template | template | template `active` | Manage; not active yet |
| Raise situation | template, title, business object, context data, severity | situation `open`, rule run | Process; template active; context data is a JSON object; the first matching active rule runs |
| Resolve situation | situation, optional action, message | situation `resolved` (manual) | Process; situation open; the action must be active |
| Change state | situation, state | situation | Process; transitions of the lifecycle (section 7); reopening clears the resolution |
| Create rule | template, action, condition, priority | rule | Manage; a comparison needs a field; active rules count against the quota |
| Delete action | action | | Manage; refused while rules use it |
| Login | user, password, tenant | token with scopes | lockout after `maxFailedLogins`; suspended tenants refused |
| Onboard tenant | id, name, plan, administrator | tenant with quotas | provider tenant, Admin |

## 4. Operational View

```
[Browser] --HTTPS--> [Approuter (XSUAA)] --JWT--> [Situation Automation service] --> [MongoDB | SQLite | JSON file]
[Source system] --raise situations (Process)----> [Situation Automation service]
[Integration / CLI] --resolutions, audit log----> [Situation Automation service]
```

Without the approuter the service serves the Fiori app under `/app`, the web interface under `/ui` and issues its own tokens.

| Role | Scopes | Activities |
|---|---|---|
| Viewer | Read | browse situations, templates, rules, actions and key figures |
| SituationProcessor | Read, Process | raise, assign, resolve, escalate, dismiss and reopen situations; apply rules |
| AutomationExpert | Read, Process, Manage | templates, rules and actions; delete situations; demo content, housekeeping |
| Administrator | all | users, roles, audit log; tenants in the provider tenant |

Scenario: an automation expert models the template `late-delivery` (procurement, high, 48 h) and two rules: delays of up to two days shift the delivery date and resolve automatically (priority 10); longer delays notify purchasing (priority 20). S/4HANA raises "PO 4500001234 two days late" with `{"delayDays": 2}`; the first rule runs and closes it. "PO 4500001301 nine days late" notifies purchasing and stays open; a processor takes it over, calls the supplier and resolves it. A situation still open after 48 hours is escalated by the housekeeping and shows up in the notifications.

## 5. Logical View

| Layer | Content |
|---|---|
| Domain | SituationTemplate, Situation, SituationAction, AutomationRule, TenantEntry, UserAccount, Role, LogEntry; enumerations (categories, severities, states, action types, operators); lifecycle (canTransition, isClosed), rule evaluation (conditionFieldValue, ruleMatches, evaluationOrder, ruleToRun), due dates, quotas, roles; message catalog (en/de) |
| Ports | driving: IManageTemplates, IManageSituations, IManageActions, IManageRules, IManageTenants, IAuthenticate, IManageUsers, IManageRoles, IHousekeeping, IAuditLog, INotifications, ISearch, statistics; driven: repositories, unit of work, IPasswordHasher, ITokenIssuer, IAuditTrail, IClock, file content store |
| Application | ResourceInteractor (generic create, change, delete) and the use cases ManageTemplates, ManageSituations (with the automation on create), ManageActions, ManageRules, ManageTenants, ManageRoles, Access, AuditLog, Housekeeping; notifications, search, statistics, demo data |
| Persistence | document repositories and compile-time mappers over memory, JSON file, SQLite and MongoDB |
| Infrastructure | configuration, security, tenant guard, language, logging, metrics, housekeeping worker, container |
| Presentation | OData v4 engine with EDM model, REST, auth, health, web interface (Diet, tabler.io, htmx), Fiori file server, CLI |

## 6. Physical View

| Target | Units | Storage |
|---|---|---|
| SAP BTP Cloud Foundry (`mta.yaml`) | situation-automation-srv, situation-automation-approuter, XSUAA, user-provided config | MongoDB service |
| Container (`backend/Dockerfile`) | one image with service, CLI and Fiori app | SQLite on `/data` |
| Kubernetes (`k8s/`) | Deployment, Service, ConfigMap, Secret, PersistentVolumeClaim | SQLite volume or MongoDB |

## 7. Information View

| Entity | Key attributes | Relations |
|---|---|---|
| TenantEntry | plan, status, limits (templates, active rules, users) | owns all other entities (tenantId) |
| SituationTemplate | name, category, severity, entityType, sourceSystem, resolutionHours, labels, status | 1 : n Situation, AutomationRule |
| Situation | name, entityId, contextData, severity, assignedTo, status, resolution, resolvedBy, detectedAt, dueAt, resolvedAt | n : 1 SituationTemplate; n : 1 SituationAction, AutomationRule (the one that resolved it) |
| SituationAction | name, actionType, target, parameters, requiresConfirmation, status | 1 : n AutomationRule |
| AutomationRule | conditionField, conditionOperator, conditionValue, priority, autoResolve, status, executions, lastExecutedAt | n : 1 SituationTemplate, SituationAction |
| UserAccount / Role | roles, language, lock state / scopes | n : m |
| LogEntry | category, severity, event, subject, actor | |
| StoredFile | name, folder, contentType, size, sha256, labels, owner | content in the file content store under its id |

Situation states: `open` → `inProgress` | `escalated` | `resolved` | `dismissed`; `inProgress` → `open` | `escalated` | `resolved` | `dismissed`; `escalated` → `inProgress` | `resolved` | `dismissed`; `resolved` and `dismissed` → `open` (reopen). Template states: `draft` → `active` ↔ `inactive`.

## 8. Architecture Decisions

| # | Decision | Rationale |
|---|---|---|
| AD-1 | Hexagonal architecture, one EDM model for REST, OData, web interface and CLI | the same validation and authorization in every channel |
| AD-2 | Rules run inside the use case that raises the situation | a source system gets the result of the automation in the answer; no lost events between storage and a rule engine |
| AD-3 | Only the first matching active rule runs, in priority order | predictable outcome; experts order rules from specific to general instead of resolving conflicts |
| AD-4 | Conditions on a single field with typed comparison (numbers, severity rank, text) | covers the common cases, stays readable as "delayDays ≤ 2" and needs no script interpreter in the service |
| AD-5 | Actions are recorded, not executed by the service | the targets need credentials and protocols of the customer; integrations carry them out from the recorded resolution |
| AD-6 | Closed situations are read-only until reopened; reopening clears the resolution | the resolution stays trustworthy for the automation rate and the audit |
| AD-7 | Quotas count templates and active rules | they are what grows with use of the service; situations are bounded by the retention |
| AD-8 | Multi tenancy through the tenant registry and the tenant of the token; XSUAA in `dedicated` mode | the same model as the other services of the platform; tenants never come from headers or parameters |
| AD-9 | Messages are stored as keys with arguments | notifications and errors read in English and German |
| AD-10 | Rights stay the four scopes; Process replaces the generic "Bind" of the platform template | one model for XSUAA role templates, tokens and the rights matrix, named after what processors do |
