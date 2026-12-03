# UML — UIM Responsibility Management Service

These diagrams use Mermaid and show the domain model, the hexagonal components, the life cycles, the agent
determination, the login, housekeeping, the language of a request and the deployment. See [README.md](README.md) for
the concepts and [nafv4.md](nafv4.md) for the architecture description.

## 1. Domain model

```mermaid
classDiagram
  direction LR
  class TeamCategory {
    TeamCategoryId id
    TenantId tenantId
    string name
    string code
    string description
  }
  class TeamType {
    TeamTypeId id
    string name
    string code
    TeamCategoryId categoryId
  }
  class Team {
    TeamId id
    string name
    TeamTypeId teamTypeId
    TeamCategoryId categoryId
    TeamId parentTeamId
    TeamStatus status
    AssignmentScope scope_
    string scopeValue
    string email
    isActive() bool
  }
  class TeamMember {
    TeamMemberId id
    TeamId teamId
    string userId
    string displayName
    string email
    MemberFunctionId functionId
    MemberRole role
    long validFrom
    long validTo
    isValidAt(at) bool
    isExpiredAt(at) bool
  }
  class MemberFunction {
    MemberFunctionId id
    string name
    string code
    FunctionStatus status
  }
  class ResponsibilityContext {
    ResponsibilityContextId id
    string name
    string objectType
    string namespace_
    ContextStatus status
  }
  class ResponsibilityRule {
    ResponsibilityRuleId id
    ResponsibilityContextId contextId
    RuleType ruleType
    RuleStatus status
    int priority
    TeamId teamId
    string[] agents
    MemberFunctionId[] functionIds
    string[] roles
    string expression
    int maxLevels
    validate()
  }
  class ResponsibilityDefinition {
    ResponsibilityDefinitionId id
    ResponsibilityContextId contextId
    ResponsibilityRuleId ruleId
    TeamId teamId
    DefinitionStatus status
    AssignmentScope scope_
    string scopeValue
    int priority
    long validFrom
    long validTo
    MemberFunctionId[] functionIds
    appliesTo(attributes, at) bool
    specificity() int
  }
  class DeterminationLog {
    DeterminationLogId id
    ResponsibilityContextId contextId
    string objectType
    string objectId
    string callerApp
    string attributes
    DeterminationStatus status
    string[] agents
    string[] agentDetails
    ResponsibilityRuleId ruleId
    ResponsibilityDefinitionId definitionId
    TeamId teamId
    int evaluatedRules
    string messageKey
    string[] messageArgs
    long durationMicros
  }
  class UserAccount {
    UserAccountId id
    string displayName
    string email
    string language
    string passwordHash
    string[] roles
    bool locked
    int failedLogins
    long lockedUntil
  }
  class Role {
    RoleId id
    string name
    string[] scopes
    bool builtIn
  }
  class LogEntry {
    LogEntryId id
    string eventType
    LogCategory category
    LogSeverity severity
    string subject
    string message
    string details
  }
  class RuleType {
    <<enumeration>>
    directAssignment
    teamBased
    businessRule
    hierarchical
  }
  class MemberRole {
    <<enumeration>>
    responsible
    accountable
    consulted
    informed
  }
  class AssignmentScope {
    <<enumeration>>
    global
    regional
    site
  }
  class DeterminationStatus {
    <<enumeration>>
    success
    noAgentFound
    error
  }
  TeamCategory "1" <-- "*" TeamType : categoryId
  TeamType "1" <-- "*" Team : teamTypeId
  Team "0..1" <-- "*" Team : parentTeamId (no cycles)
  Team "1" <-- "*" TeamMember : teamId
  MemberFunction "0..1" <-- "*" TeamMember : functionId
  ResponsibilityContext "1" <-- "*" ResponsibilityRule : contextId
  ResponsibilityContext "1" <-- "*" ResponsibilityDefinition : contextId
  ResponsibilityRule "0..1" <-- "*" ResponsibilityDefinition : ruleId (same context)
  Team "0..1" <-- "*" ResponsibilityRule : teamId
  Team "0..1" <-- "*" ResponsibilityDefinition : teamId
  ResponsibilityContext "1" <-- "*" DeterminationLog : contextId
  UserAccount "*" --> "*" Role : roles
  ResponsibilityRule ..> RuleType
  TeamMember ..> MemberRole
  ResponsibilityDefinition ..> AssignmentScope
  DeterminationLog ..> DeterminationStatus
```

Every entity has `TenantEntity` members (`id`, `tenantId`, `createdAt/By`, `updatedAt/By`) and is stored as one
document per entity in the collections `rsp.*`. Ids are typed (`mixin IdTemplate!X`), so a `TeamId` cannot be passed
where a `ResponsibilityRuleId` is expected.

### Domain services

```mermaid
classDiagram
  class determination {
    <<module>>
    determineAgents(context, rules, definitions, ITeamDirectory, DeterminationQuery) DeterminationOutcome
  }
  class ITeamDirectory {
    <<interface>>
    team(TeamId) Team
    members(TeamId) TeamMember[]
  }
  class DeterminationQuery {
    Json attributes
    long at
    string[] roles
  }
  class DeterminationOutcome {
    DeterminationStatus status
    Agent[] agents
    ResponsibilityRuleId ruleId
    ResponsibilityDefinitionId definitionId
    TeamId teamId
    int evaluatedRules
    string messageKey
    string[] messageArgs
  }
  class Agent {
    string userId
    string displayName
    string email
    MemberRole role
    string functionId
    string teamId
    toDetail() string
    fromDetail(string)$ Agent
  }
  class expressions {
    <<module>>
    parse / evaluate business rule conditions
    error.invalidExpression + position
  }
  class hierarchy {
    <<module>>
    ancestorsOf(team, parentOf) TeamId[]
    wouldCycle(team, parent, parentOf) bool
  }
  class RepositoryTeamDirectory
  determination ..> ITeamDirectory
  determination ..> expressions
  determination ..> hierarchy
  determination --> DeterminationOutcome
  DeterminationOutcome *-- Agent
  RepositoryTeamDirectory ..|> ITeamDirectory : application (caches per call)
```

The determination is pure: it has no storage and no clock. The use case gives it the rules, the definitions, a team
directory and the time, so the same code serves determinations, simulations at any date and unit tests.

## 2. Hexagonal components

```mermaid
flowchart LR
  subgraph Presentation["presentation (driving adapters)"]
    ODATA[OData v4 controller<br/>RspODataEngine + EDM model]
    REST[RspApiController<br/>/api/v1/responsibility]
    AUTH[AuthController<br/>/auth]
    HEALTH[RspHealthController<br/>/health]
    WEB[FrontendController<br/>/app]
    CLI[uim-responsibility-cli]
    GUI[GtkD entity browser]
  end
  subgraph Ports["ports"]
    UC[[IManageCategories · IManageTeamTypes · IManageTeams · IManageMembers · IManageFunctions<br/>IManageContexts · IManageRules · IManageDefinitions<br/>IDetermineAgents · IDeterminationLogs · IHousekeeping<br/>IAuthenticate · IManageUsers · IManageRoles · IAuditLog]]
    REPO[[IRspRepository&lt;E,Id&gt; · IDeterminationLogRepository · ILogEntryRepository]]
    GW[[IClock · IPasswordHasher · ITokenIssuer]]
    MSG[[IAuditTrail]]
    UOW[[IRspUnitOfWork]]
  end
  subgraph Application["application"]
    IA[ResourceInteractor · Manage*UseCase<br/>DetermineAgentsUseCase · DeterminationLogsUseCase<br/>HousekeepingUseCase · AccessUseCase]
    SVC[Statistics · Capabilities · Demo data]
  end
  subgraph Domain["domain"]
    ENT[Entities · determination · expressions · hierarchy · roles · names · EN/DE messages]
  end
  subgraph Persistence["persistence (driven adapters)"]
    DOCREPO[DocumentRepository&lt;E,Id&gt;<br/>entity ↔ record mapping]
    STORE[(Memory · JSON file · SQLite · MongoDB)]
  end
  subgraph Infrastructure["infrastructure"]
    SEC[SecuritySetup · Hs256TokenIssuer · Pbkdf2PasswordHasher]
    CFG[RspConfig loader]
    I18N[withLanguage · localizedMessage]
    LOG[LoggingAuditTrail]
    WRK[HousekeepingWorker]
    CONT[RspContainer composition root]
  end
  ODATA & REST & CLI & GUI --> UC
  AUTH --> UC
  UC -.implemented by.-> IA
  IA --> ENT
  IA --> REPO & GW & MSG & UOW
  REPO -.implemented by.-> DOCREPO --> STORE
  GW -.implemented by.-> SEC
  MSG -.implemented by.-> LOG
  WRK --> UC
  CONT --> IA & DOCREPO & SEC & LOG
```

REST, CLI and GUI all call the same `RspODataEngine`. That makes validation, authorization, derived facts (team paths,
names of referenced objects, member counts, effective definitions) and error messages identical on every channel.

## 3. Life cycles

```mermaid
stateDiagram-v2
  direction LR
  state Team {
    [*] --> active
    active --> inactive : SetTeamStatus
    inactive --> active : SetTeamStatus
    active --> archived : SetTeamStatus
    inactive --> archived : SetTeamStatus
    archived --> active : SetTeamStatus
  }
  state Rule {
    [*] --> r_active
    r_active: active
    r_inactive: inactive
    r_draft: draft
    r_active --> r_inactive
    r_inactive --> r_active
    r_draft --> r_active
    r_active --> r_draft
  }
  state Membership {
    [*] --> future : validFrom > today
    [*] --> valid
    future --> valid : validFrom reached
    valid --> expired : after validTo
    expired --> [*] : housekeeping after memberRetentionDays
  }
  state Definition {
    [*] --> effective
    effective --> d_inactive : housekeeping after validTo
    d_inactive: inactive
    d_inactive --> effective : status active, new validity
  }
```

Only an **active** team finds agents and takes new members (archived teams take none). Only **active** rules and
definitions are evaluated. Only memberships that are **valid at the time** count.

## 4. Agent determination

```mermaid
flowchart TD
  Q["DetermineRequest<br/>context id or object type, objectId, attributes, roles, at, simulate"] --> S{scope}
  S -- "simulate: Read<br/>determine: Determine" --> C[find the context]
  C -- "unknown / inactive / wrong object type" --> ERR["log status error (not for simulations)<br/>→ 404 / 422"]
  C -- ok --> D1["1 · definitions that apply<br/>active, valid at 'at', scope matches region / site<br/>order: site, regional, global, priority"]
  D1 --> E1{agents?}
  E1 -- yes --> OK
  E1 -- no --> D2["2 · active rules no active definition binds<br/>by priority"]
  D2 --> E2{agents?}
  E2 -- yes --> OK["status success<br/>agents, rule, definition, team, det.found"]
  E2 -- no --> NONE["status noAgentFound<br/>det.noAgents / det.noRules"]
  OK & NONE --> L{simulate?}
  L -- no --> LOG[(DeterminationLog + audit entry)]
  L -- yes --> RES[result only]
  LOG --> RES
```

How a rule finds agents:

```mermaid
flowchart LR
  R{rule type} -- directAssignment --> A1[the listed agents]
  R -- businessRule --> X{condition matches<br/>the attributes?}
  X -- no --> N[no agents]
  X -- yes --> T0{team?}
  T0 -- no --> A1
  T0 -- yes --> TB
  R -- teamBased --> TB["active team → members<br/>valid at 'at' · RACI roles (default R, A) · functions"]
  R -- hierarchical --> TB
  TB -- "none and hierarchical" --> P["parent team<br/>(up to maxLevels)"] --> TB
```

## 5. Sequence: an application determines agents

```mermaid
sequenceDiagram
  actor App as Application (scope Determine)
  participant API as RspApiController / RspODataEngine
  participant UC as DetermineAgentsUseCase
  participant R as Repositories
  participant D as determineAgents (domain)
  participant L as LoggingAuditTrail
  App->>API: POST /api/v1/responsibility/determine {contextId, objectId, attributes}
  API->>UC: determine(DetermineRequest)
  UC->>UC: caller.require(Determine), parse attributes, roles, time
  UC->>R: contexts.findById
  UC->>R: rules / definitions of the context
  UC->>D: determineAgents(context, rules, definitions, RepositoryTeamDirectory, query)
  D->>R: teams, members (through the directory, cached per call)
  D-->>UC: DeterminationOutcome
  UC->>R: determinations.save(log)
  UC->>L: determination.succeeded | determination.noAgentFound
  UC-->>API: DeterminationLog
  API-->>App: 201 {status, agents, agentDetails, ruleName, definitionName, teamName, message}
```

## 6. Authorization of a call

```mermaid
flowchart TD
  A[HTTP request] --> B{authentication mode}
  B -- open --> T[Caller.system: every scope]
  B -- jwt / xsuaa --> C{valid bearer token?}
  C -- no --> R401[401]
  C -- yes --> D[RequestContext: tenant zid, user, scopes]
  D --> E{entity set / action scope<br/>RspODataEngine.enforceScopes}
  E -- missing --> R403[403 Missing scope]
  E -- ok --> F[use case with Caller.withScopes]
  T --> F
  F --> G{"use case scope check<br/>Read · Determine · Maintain · Configure (⊇ Maintain) · Admin"}
  G -- missing --> R403b[403]
  G -- ok --> H[business rules]
  H -- violated --> R422[409 conflict / 422 rule violation]
  H -- ok --> OK[200 / 201 / 204 + audit entry]
```

## 7. Sequence: login with the built-in JWT

```mermaid
sequenceDiagram
  actor U as User
  participant UI as Fiori app (Component.js)
  participant A as AuthController
  participant UC as AccessUseCase
  participant H as Pbkdf2PasswordHasher
  participant I as Hs256TokenIssuer
  participant L as LoggingAuditTrail
  UI->>A: GET /auth/config
  A-->>UI: {mode: jwt, loginRequired: true}
  U->>UI: user, password (language EN/DE)
  UI->>A: POST /auth/login
  A->>UC: login(LoginRequest)
  UC->>H: verify(password, passwordHash)
  alt wrong password or locked
    UC->>L: login.failed (or login.locked)
    UC-->>A: unauthorized
    A-->>UI: 401 (localized message)
  else ok
    UC->>UC: scopes = union(roles.scopes)
    UC->>I: issue(tenant, user, scopes)
    UC->>L: login.succeeded
    A-->>UI: {access_token, expires_in, scope, user}
    UI->>UI: ODataModel with Authorization: Bearer …
  end
```

## 8. Housekeeping

```mermaid
sequenceDiagram
  participant W as HousekeepingWorker (timer)
  participant H as HousekeepingUseCase
  participant R as Repositories
  W->>H: run(tenant, system)
  activate H
  H->>R: remove audit log entries older than logRetentionDays
  H->>R: remove determinations older than determinationRetentionDays
  H->>R: remove memberships expired longer than memberRetentionDays
  H->>R: active definitions past validTo → inactive (warning)
  deactivate H
  H-->>W: HousekeepingResult → metrics (/health)
```

## 9. Language of a request

```mermaid
sequenceDiagram
  participant B as Browser (sap-language / Accept-Language: de)
  participant M as withLanguage middleware
  participant E as RspODataEngine
  participant C as Message catalog (EN/DE)
  B->>M: request
  M->>M: normalizeLanguage → task-local "de"
  M->>E: handler
  alt business error
    E->>E: ResponsibilityException(key, args)
    E->>C: renderMessage("de", key, args)
    C-->>E: "Team 'x' wurde nicht gefunden"
  else determination log row
    E->>C: renderMessage("de", log.messageKey, log.messageArgs)
    C-->>E: "1 Bearbeiter durch Regel 'large' ermittelt"
  end
  E-->>B: answer + Content-Language: de
```

Stored determinations keep a message key with its arguments, never rendered text. Each reader therefore sees the
message in their own language.

## 10. Deployment

```mermaid
flowchart LR
  subgraph BTP["SAP BTP Cloud Foundry (mta.yaml)"]
    AR[responsibility-approuter<br/>Fiori app in resources/]
    SRV[responsibility-srv<br/>uim-responsibility-platform-service]
    XS[(XSUAA)]
    MDB[(MongoDB)]
    CFGS[(responsibility-config<br/>user-provided)]
    AR -- forwardAuthToken --> SRV
    AR --- XS
    SRV --- XS
    SRV --- MDB
    SRV --- CFGS
  end
  subgraph K8S["Kubernetes (k8s/)"]
    POD[Deployment responsibility-service<br/>container :8118] --- PVC[(PVC /data<br/>SQLite or file)]
    SEC[(Secret: JWT secret,<br/>admin password, Mongo URI)] --- POD
  end
  USER((Browser)) --> AR
  USER --> POD
  APPS((Business applications)) -- "POST /determine<br/>(scope Determine)" --> AR
```
