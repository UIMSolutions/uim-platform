# UML — Automation Pilot Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    OData[OData V4 engine<br/>model.d · engine.d]
    REST[REST controller<br/>api.d]
    Auth[Auth controller<br/>login · token · password]
    CLI[CLI]
    GUI[GtkD GUI]
    UI[Static Fiori UI /app]
  end
  subgraph Application
    UC[Use cases<br/>catalogs · commands · input sets · executions<br/>schedules · triggers · accounts · tenants · IAM · housekeeping]
    SVC[Services<br/>catalog · statistics · search · notifications · demo data]
  end
  subgraph Domain
    ENT[Entities<br/>Catalog · Command · InputSet · Execution · Schedule · Trigger · ServiceAccount]
    ENG[Engine<br/>advance · decideApproval · evaluateOutputs]
    EXP[Expressions · Definitions · Cron]
  end
  subgraph Ports
    REPO[(Repositories)]
    HTTP[IHttpGateway]
    CRED[Hasher · Token issuer · Secret generator]
  end
  subgraph Adapters
    PERS[Persistence<br/>memory · file · SQLite · MongoDB]
    GW[Simulated / vibe.d HTTP gateway]
    SEC[PBKDF2 · JWT · XSUAA]
    WRK[Housekeeping worker]
  end
  OData --> UC
  REST --> UC
  Auth --> UC
  CLI --> UC
  GUI --> UC
  UC --> ENT
  UC --> ENG
  ENG --> EXP
  UC --> REPO
  ENG --> HTTP
  UC --> CRED
  REPO -.implemented by.-> PERS
  HTTP -.implemented by.-> GW
  CRED -.implemented by.-> SEC
  WRK --> UC
  SVC --> REPO
```

## Class diagram — domain entities

```mermaid
classDiagram
  class Catalog {
    CatalogId id
    string name
    string version_
    string[] labels
    bool builtIn
  }
  class Command {
    CommandId id
    string catalogId
    string name
    string version_
    string parameters
    string steps
    string outputs
    long timeoutSeconds
    bool deprecated_
    bool builtIn
    definition() CommandDefinition
  }
  class CommandDefinition {
    ParameterDef[] parameters
    StepDef[] steps
    OutputDef[] outputs
    hasApproval() bool
  }
  class StepDef {
    string name
    StepKind kind
    string[string] config
    ErrorPolicy onError
    int retries
  }
  class InputSet {
    InputSetId id
    string commandId
    string[] values
    string[] sensitiveKeys
  }
  class Execution {
    ExecutionId id
    CommandId commandId
    ExecutionStatus status
    ExecutionTrigger trigger
    string[] input
    string[] runtimeInput
    string stepRuns
    int currentStep
    string[] outputs
    long deadline
    string retryOf
    runs() StepRun[]
    waitingStep() string
    progressPercent() long
    finish(status, message, at)
  }
  class StepRun {
    string name
    StepKind kind
    StepStatus status
    int attempts
    string[string] output
    string decidedBy
  }
  class Schedule {
    ScheduleId id
    string commandId
    ScheduleKind kind
    string cron
    long runAt
    ScheduleStatus status
    long nextRunAt
    nextAfter(time) long
    isDueAt(time) bool
  }
  class Trigger {
    TriggerId id
    string eventType
    string source
    string condition
    string[] inputMapping
    bool active
    matches(AutomationEvent) bool
    mappedInput(AutomationEvent) string[]
  }
  class ServiceAccount {
    ServiceAccountId id
    string[] scopes
    AccountStatus status
    string secretHash
    long expiresAt
    isUsableAt(time) bool
  }
  Catalog "1" --> "*" Command
  Command ..> CommandDefinition
  CommandDefinition "1" *-- "*" StepDef
  Command "1" --> "*" InputSet
  Command "1" --> "*" Execution
  Command "1" --> "*" Schedule
  Command "1" --> "*" Trigger
  Execution "1" *-- "*" StepRun
  Execution --> Execution : retryOf
```

All entities mix in `TenantEntity` (tenantId, createdAt/By, updatedAt/By).

## State machine — execution

```mermaid
stateDiagram-v2
  [*] --> running : ExecuteCommand / schedule / event / retry
  running --> waiting : approval step
  waiting --> running : approved (by someone other than the starter)
  waiting --> failed : rejected
  running --> succeeded : last step or a condition with otherwise=stop
  running --> failed : step failed (after its retries, onError=fail)
  running --> cancelled : CancelExecution
  waiting --> cancelled : CancelExecution
  running --> timedOut : deadline passed (housekeeping)
  waiting --> timedOut : deadline passed (housekeeping)
  failed --> [*]
  succeeded --> [*]
  cancelled --> [*]
  timedOut --> [*]
```

## Sequence — execute a command with an approval

```mermaid
sequenceDiagram
  actor Op as Operator (Execute)
  actor Mgr as Approver (Execute)
  participant UI as Fiori UI
  participant API as OData / REST
  participant UC as ManageExecutionsUseCase
  participant ENG as Engine
  participant GW as IHttpGateway
  participant DB as ExecutionRepository
  Op->>UI: Execute "cf-scale-app-approved"
  UI->>API: POST ExecuteCommand(commandId, input)
  API->>UC: execute(tenant, command, input, caller)
  UC->>UC: scopes, tenant active, quota per day
  UC->>ENG: advance(execution, definition, input, env)
  ENG-->>UC: waiting at step "approve"
  UC->>DB: save (status waiting)
  API-->>UI: Execution (waiting)
  Note over Mgr: notification "approval" (bell)
  Mgr->>UI: Approve
  UI->>API: POST DecideExecution(id, approve)
  API->>UC: decide(id, approve, caller)
  UC->>UC: caller ≠ starter (four eyes)
  UC->>ENG: decideApproval + advance
  ENG->>GW: POST …/processes/web/actions/scale
  GW-->>ENG: 200
  ENG-->>UC: succeeded, outputs
  UC->>DB: save (finished, runtime input cleared)
  API-->>UI: Execution (succeeded)
```

## Sequence — event trigger

```mermaid
sequenceDiagram
  participant Mon as Monitoring (service account)
  participant Auth as /auth/token
  participant API as REST /events
  participant UC as ManageExecutionsUseCase
  participant TR as TriggerRepository
  Mon->>Auth: client_credentials (client id, secret)
  Auth-->>Mon: access_token (scopes of the account)
  Mon->>API: POST /events {type, source, data}
  API->>UC: publish(event)
  UC->>TR: active triggers of the tenant
  loop every trigger that matches (type / prefix*, source, condition)
    UC->>UC: execute(command, inputSet + mappedInput, trigger=event)
  end
  API-->>Mon: 202 {executions, executionIds}
```

## Frontend structure

```text
frontend/
├── Component.js            login first → OData V4 model with bearer token; language from the profile
├── manifest.json           routes: overview, catalogs, commands, command/{id}/:tab:, executions, execution/{id},
│                           schedules/:tab:, accounts, admin/:tab:
├── view/                   App (ShellBar, SideNavigation), Overview, Catalogs, Commands, CommandDetail,
│                           Executions, ExecutionDetail, Schedules, Accounts, Admin
├── controller/             BaseController (dialogs, actions, navigation to search hits / notifications),
│                           App (search, notifications, help, user menu), one controller per view
├── fragment/               dialogs: Catalog, Command, InputSet, Copy, Import, Execute, Decision, Cancel, Event,
│                           Schedule, Trigger, Account, Secret, User, Role, Tenant; Login, Password, Profile,
│                           Settings, UserMenu, NotificationsPopover, SearchDialog, HelpDialog
├── model/                  models (forms, lists, KPIs), dialogs (payloads), formatter, session, settings, notifications
├── i18n/                   i18n.properties (en), i18n_de.properties (de)
├── localService/           metadata.xml ($metadata of the backend)
└── test/                   QUnit (formatter, models, dialogs, session, settings), OPA journey
```
