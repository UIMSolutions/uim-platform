# UML — Datasphere Composer Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    OData[ODataController<br/>ComposerODataEngine]
    REST[ComposerApiController<br/>/api/v1/datasphere-composer]
    Auth[AuthController /auth]
    Web[FrontendController /app]
    CLI[CLI commands]
  end
  subgraph Application
    CAT[ManageProviders, Products, Rules,<br/>Configs, Mappings, Records]
    CMP[ComposeUseCase, ProfilesUseCase]
    ACC[AccessUseCase, ManageRoles,<br/>ManageTenants, AuditLog, Housekeeping]
    SVC[NotificationService, SearchService,<br/>ComposerStatisticsService]
  end
  subgraph Domain
    CHK[Composition checker]
    UNI[Unifier: map, match, merge, survive]
    ENT[Entities, quotas, roles,<br/>messages en/de]
  end
  subgraph Driven[Driven ports]
    REPO[Repositories, unit of work]
    SEC[IPasswordHasher, ITokenIssuer, IClock]
  end
  subgraph Adapters
    DOC[DocumentRepository + mappers]
    STORE[(memory / JSON / SQLite / MongoDB)]
    CRY[Pbkdf2PasswordHasher, Hs256TokenIssuer]
  end
  WRK[HousekeepingWorker]
  REST --> OData
  OData & CLI --> CAT & CMP & ACC & SVC
  Auth --> ACC
  WRK --> ACC
  CAT & CMP & ACC --> ENT
  CMP --> CHK & UNI
  CAT & CMP & ACC & SVC --> REPO
  ACC --> SEC
  REPO --> DOC --> STORE
  SEC --> CRY
```

## Class diagram — domain

```mermaid
classDiagram
  class DataProvider {
    string name
    SystemType systemType
    ProviderStatus status
    string connectionUrl
    string region
  }
  class DataProduct {
    DataProviderId providerId
    string name
    string namespace
    string schemaVersion
    string schema
    ProductStatus status
    bool enabled
    attributes() AttributeSchema[]
  }
  class DataSourceConfig {
    DataProductId dataProductId
    QualityRank qualityRank
    TimestampFormat timestampFormat
    string timestampField
    IdentifierMapping[] identifierMappings
    UnificationRuleId[] disabledRuleIds
    bool enabled
  }
  class AttributeMapping {
    DataSourceConfigId configId
    string sourceAttributeName
    string targetAttributeName
    TransformationType transformation
    string transformationParameter
    string delimiter
    int sortOrder
    bool active
  }
  class SourceRecord {
    DataProductId dataProductId
    string externalId
    string attributes
    values() string[string]
  }
  class UnificationRule {
    string name
    int priority
    UnificationModel model
    string[] identifierAttributes
    int matchThreshold
    bool unique_
    bool triggerMerge
    bool preventMerge
    bool active
  }
  class CompositionRun {
    string name
    RunStatus status
    long startedAt
    long finishedAt
    int processedRecords
    int createdProfiles
    int mergedProfiles
    int matches
    int preventedMerges
    Finding[] findings
    string[] runLog
    mergeRatePercent() int
  }
  class CustomerProfile {
    string externalId
    string fullName
    string email
    string phone
    string city
    DataProductId[] sourceProductIds
    SourceRecordId[] sourceRecordIds
    CompositionRunId runId
    name() string
  }
  class Finding {
    FindingSeverity severity
    string code
    string objectType
    string objectId
    message(language) string
  }
  class TenantEntry {
    Plan plan
    TenantStatus status
    long maxDataProducts
    long maxRunsPerDay
    long maxUsers
  }
  class UserAccount {
    string displayName
    string language
    string[] roles
    bool locked
  }
  class Role {
    string name
    string[] scopes
    bool builtIn
  }
  DataProvider "1" --> "*" DataProduct
  DataProduct "1" --> "0..1" DataSourceConfig
  DataProduct "1" --> "*" SourceRecord
  DataSourceConfig "1" --> "*" AttributeMapping
  DataSourceConfig ..> UnificationRule : disables / maps identifiers
  CompositionRun "1" --> "*" Finding
  CompositionRun "1" --> "*" CustomerProfile
  CustomerProfile ..> SourceRecord : composed from
  UserAccount "*" --> "*" Role
```

Every entity carries `tenantId`, `createdAt/By` and `updatedAt/By`. TenantEntry lives in the provider tenant.

## State diagrams

### Composition run

```mermaid
stateDiagram-v2
  [*] --> completed : plan without errors, records mapped and merged
  [*] --> failed : errors in the check (no data product, no rule)
  completed --> [*] : housekeeping after runRetentionDays (not the latest successful run)
  failed --> [*] : housekeeping or delete
```

A run is synchronous: the request that starts it returns the finished run.

### Freshness of the profiles

```mermaid
stateDiagram-v2
  [*] --> neverComposed : records but no run
  neverComposed --> current : run completed
  current --> outdated : configuration, mapping, rule or record changed after the run
  outdated --> current : run completed
```

The notifications report `neverComposed` and `profilesOutdated`.

## Sequence — composition run

```mermaid
sequenceDiagram
  actor O as Operator
  participant UI as Fiori UI
  participant API as OData engine
  participant C as ComposeUseCase
  participant K as Composition checker
  participant U as Unifier
  participant R as Repositories
  O->>UI: Start run (data products)
  UI->>API: StartRun
  API->>C: start(request)
  C->>C: scope Compose, daily run quota
  C->>R: providers, products, configs, mappings, rules, records
  C->>K: planComposition
  alt errors
    C->>R: save failed run with findings
  else plan
    C->>U: map records, match by rules, merge, survivorship
    C->>R: replace the profiles (one batch), save completed run
  end
  C-->>UI: run with figures, findings and log
```

## Sequence — request of a tenant user

```mermaid
sequenceDiagram
  participant UI as Browser
  participant G as Tenant guard
  participant API as OData engine
  participant U as Use case
  participant R as Repository
  UI->>G: request with token
  G->>G: verify the token, tenant from the token
  alt tenant suspended
    G-->>UI: 403
  else active
    G->>API: caller (user, scopes, tenant)
    API->>U: command
    U->>U: scope check
    U->>R: read and write in the tenant
    U-->>UI: result in the caller's language
  end
```
