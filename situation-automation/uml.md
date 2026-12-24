# UML — Situation Automation Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Clients
    UI[Fiori app /app]
    WEB[Web interface /ui]
    SRC[Source systems]
    CLI[CLI]
  end
  AR[Approuter + XSUAA]
  subgraph Presentation
    OD[OData v4 engine + EDM model]
    REST[REST controller]
    AUTH[Auth / health controllers]
    WV[Diet pages tabler.io + htmx]
    CMD[CLI commands]
  end
  subgraph Application
    UC[Use cases: templates, situations, actions, rules, tenants, users, roles, housekeeping]
    AS[Services: statistics, notifications, search, capabilities, demo data]
  end
  subgraph Domain
    ENT[Entities: SituationTemplate, Situation, SituationAction, AutomationRule, TenantEntry, UserAccount, Role, LogEntry]
    DS[Domain services: lifecycle, rule evaluation, due dates, quotas]
    MSG[Message catalog en/de]
  end
  subgraph Ports
    DRV[Driving ports IManage*]
    DRN[Driven ports: repositories, IClock, IAuditTrail, ITokenIssuer, IPasswordHasher]
  end
  subgraph Persistence
    REPO[Document repositories + mappers]
    ST[(memory / JSON file / SQLite / MongoDB)]
  end
  subgraph Infrastructure
    CFG[Configuration]
    SEC[Security JWT / XSUAA, tenant guard]
    WRK[Housekeeping worker]
  end
  UI --> AR --> OD
  UI --> OD
  WEB --> WV
  SRC --> REST
  CLI --> CMD
  REST --> OD
  WV --> DRV
  CMD --> OD
  OD --> DRV
  AUTH --> DRV
  DRV --> UC
  UC --> AS
  UC --> ENT
  UC --> DS
  UC --> DRN
  DRN --> REPO --> ST
  SEC --> OD
  WRK --> UC
  CFG --> SEC
```

## Class diagram — domain

```mermaid
classDiagram
  class TenantEntry {
    +string name
    +Plan plan
    +TenantStatus status
    +int maxTemplates
    +int maxRules
    +int maxUsers
  }
  class SituationTemplate {
    +SituationTemplateId id
    +string name
    +SituationCategory category
    +SituationSeverity severity
    +string entityType
    +string sourceSystem
    +int resolutionHours
    +string[] labels
    +TemplateStatus status
    +isActive() bool
    +validate()
  }
  class Situation {
    +SituationId id
    +SituationTemplateId situationTemplateId
    +string name
    +string entityId
    +string contextData
    +SituationSeverity severity
    +string assignedTo
    +SituationStatus status
    +ResolutionType resolution
    +SituationActionId actionId
    +AutomationRuleId ruleId
    +string resolvedBy
    +long detectedAt
    +long dueAt
    +long resolvedAt
    +isClosed() bool
    +validate()
  }
  class SituationAction {
    +SituationActionId id
    +string name
    +ActionType actionType
    +string target
    +string parameters
    +bool requiresConfirmation
    +ActionStatus status
    +validate()
  }
  class AutomationRule {
    +AutomationRuleId id
    +SituationTemplateId situationTemplateId
    +SituationActionId actionId
    +string conditionField
    +ConditionOperator conditionOperator
    +string conditionValue
    +int priority
    +bool autoResolve
    +RuleStatus status
    +int executions
    +long lastExecutedAt
    +validate()
  }
  class AutomationService {
    <<domain service>>
    +conditionFieldValue(Situation, field) string
    +ruleMatches(AutomationRule, Situation) bool
    +evaluationOrder(AutomationRule[]) AutomationRule[]
    +ruleToRun(rules, situation, actionActive) AutomationRule
    +dueAtFor(detectedAt, resolutionHours) long
  }
  TenantEntry "1" --> "*" SituationTemplate : owns
  SituationTemplate "1" --> "*" Situation
  SituationTemplate "1" --> "*" AutomationRule
  SituationAction "1" --> "*" AutomationRule
  Situation "*" --> "0..1" SituationAction : resolved with
  Situation "*" --> "0..1" AutomationRule : resolved by
  AutomationService ..> AutomationRule
  AutomationService ..> Situation
```

## State diagrams

### Situation

```mermaid
stateDiagram-v2
  [*] --> open : raised (active template)
  open --> inProgress : assign / change state
  open --> escalated : escalate / overdue (housekeeping)
  inProgress --> open
  inProgress --> escalated
  escalated --> inProgress
  open --> resolved : resolve / rule with autoResolve
  inProgress --> resolved
  escalated --> resolved
  open --> dismissed
  inProgress --> dismissed
  escalated --> dismissed
  resolved --> open : reopen (clears the resolution)
  dismissed --> open : reopen
  resolved --> [*] : retention
  dismissed --> [*] : retention
```

### Situation template

```mermaid
stateDiagram-v2
  [*] --> draft : create
  draft --> active : activate
  active --> inactive : deactivate (open situations stay)
  inactive --> active : activate
```

## Sequence — raise a situation with automation

```mermaid
sequenceDiagram
  participant S as Source system
  participant O as OData / REST
  participant U as ManageSituationsUseCase
  participant D as AutomationService
  participant R as Repositories
  S->>O: POST Situations {template, name, contextData}
  O->>U: create(command, caller with Process)
  U->>R: template (must be active)
  U->>U: severity default, dueAt = detectedAt + resolutionHours
  U->>R: save situation (open)
  U->>R: active rules of the template, actions
  U->>D: ruleToRun(rules, situation, actionActive)
  alt a rule matches
    D-->>U: first rule by priority
    U->>R: rule.executions + 1, lastExecutedAt
    U->>R: situation: actionId, ruleId (resolved, automatic, by "automation" if autoResolve)
    U->>R: audit automationRule.executed, situation.automated
  else no rule
    D-->>U: none
  end
  U-->>O: situation
  O-->>S: 201 with status and resolution
```

## Sequence — processing by a processor

```mermaid
sequenceDiagram
  actor P as Processor
  participant UI as Fiori app
  participant O as OData
  participant U as ManageSituationsUseCase
  P->>UI: Assign (Situations page)
  UI->>O: AssignSituation(id, user)
  O->>U: assign (processor set)
  P->>UI: Resolve, choose action
  UI->>O: ResolveSituation(id, actionId, message)
  O->>U: resolve (action active? situation open?)
  U-->>O: situation resolved (manual, resolvedBy)
  O-->>UI: toast, key figures refreshed
```

## Frontend structure

```mermaid
flowchart TB
  C[Component.js + manifest.json] --> APP[App view: ShellBar search, notifications, help, user menu; SideNavigation]
  APP --> OV[Overview: KPIs, quotas, attention and open situations]
  APP --> SI[Situations: filters, processing toolbar]
  APP --> TL[Templates] --> TD[TemplateDetail: info, situations, rules tabs]
  APP --> RU[Rules]
  APP --> AC[Actions]
  APP --> AD[Admin: users, roles, tenants, audit log]
  BC[BaseController: dialogs, actions, navigation, filters] -.-> OV & SI & TL & TD & RU & AC & AD
  M[model: models, dialogs, formatter, session, settings, notifications] -.-> BC
  F[fragments: Template, Situation, Action, Rule, Assign, Resolve, Escalate, Dismiss, SituationStatus, Login, Password, Profile, Settings, Help, User, Role, Tenant] -.-> BC
```

## Web interface (tabler.io)

```mermaid
flowchart LR
  L[/ui/login/] --> D[/ui dashboard/]
  D --> S[/ui/situations?status=…/]
  D --> T[/ui/templates/]
  D --> R[/ui/rules/]
  D --> A[/ui/actions/]
  D --> F[/ui/files/]
  D --> U[/ui/users, /ui/roles, /ui/audit/]
  D --> P[/ui/profile/]
  S --> PS[right sidebar: details, assign, change state, resolve, apply rules]
  T --> PM[right sidebar: create, change, delete]
  R --> PM
  A --> PM
```
