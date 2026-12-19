# UML — Integration Suite Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    OData[OData V4 engine<br/>model.d · engine.d]
    REST[REST controller<br/>api.d · raw messages · events]
    Auth[Auth controller<br/>login · token · password]
    CLI[CLI]
    UI[Static Fiori UI /app]
    CON[tabler console /ui<br/>console.d · page.d · i18n.d · views/*.dt]
  end
  subgraph Application
    UC[Use cases<br/>packages · flows · mappings · messages · APIs · queues<br/>subscriptions · partners · webhooks · accounts · tenants · IAM · housekeeping]
    SVC[Services<br/>statistics · search · notifications · capabilities · demo data]
    WD[WebhookDispatcher]
  end
  subgraph Domain
    ENT[Entities<br/>IntegrationPackage · IntegrationFlow · MessageMapping · MessageLog<br/>ApiProxy · ApiProduct · MessageQueue · TopicSubscription · TradingPartner]
    RT[Runtime<br/>deploymentBlocker · deploymentFailure · processMessage]
    NAM[Names<br/>topics · topicMatches · base paths · versions]
    QUO[Quotas · built-in roles]
  end
  subgraph Ports
    REPO[(Repositories)]
    HTTP[IHttpGateway]
    FS[(IFileStorage)]
    CRED[Hasher · Token issuer · Secret generator]
  end
  subgraph Adapters
    PERS[Persistence<br/>memory · file · SQLite · MongoDB]
    GW[Simulated / vibe.d HTTP gateway]
    FSA[File storage<br/>memory · filesystem]
    SEC[PBKDF2 · JWT · XSUAA]
    WRK[Housekeeping worker]
  end
  UI --> OData
  UI --> REST
  CON --> UC
  CON --> SVC
  OData --> UC
  REST --> UC
  Auth --> UC
  CLI --> OData
  UC --> ENT
  UC --> RT
  UC --> NAM
  UC --> QUO
  UC --> REPO
  UC --> WD
  SVC --> REPO
  WD --> HTTP
  UC --> CRED
  REPO -.implemented by.-> PERS
  HTTP -.implemented by.-> GW
  UC --> FS
  FS -.implemented by.-> FSA
  CRED -.implemented by.-> SEC
  WRK --> UC
```

## Class diagram — domain entities

```mermaid
classDiagram
  class IntegrationPackage {
    id · name · shortText · version
    vendor · category · tags[]
    status: draft | released | deprecated
  }
  class IntegrationFlow {
    id · packageId · name · version
    direction: inbound | outbound | bidirectional
    senderAdapter · senderEndpoint
    receiverAdapter · receiverEndpoint
    mappingId · steps[] · timeoutSeconds
    runtimeStatus: notDeployed | started | error
    deployedVersion · deployedAt · deployedBy · deploymentError
    hasUndeployedChanges()
    isStarted()
  }
  class MessageMapping {
    id · packageId · name · version
    status: draft | active | deprecated
    sourceStandard · targetStandard
    sourceSchema · targetSchema
    mappingExpression
    rules()
  }
  class MessageLog {
    id · flowId · flowVersion
    status: completed | failed | retried | cancelled
    sender · receiver · correlationId
    sizeBytes · durationMs · error
    payload (only while failed)
    retryOf · retriedBy · attempt · channel · processedAt
  }
  class ApiProxy {
    id · name · title · version
    basePath · targetEndpoint
    policies[] · tags[]
    status: draft | published | deprecated | retired
    publishedAt · isLive()
  }
  class ApiProduct {
    id · name · title
    apiProxyIds[] · environments[] · oauthScopes[]
    quotaPerMinute · isPublic · status
  }
  class MessageQueue {
    id · name · status: active | suspended
    maxMessages · maxMessageSizeKb · retentionHours
    deadMessageQueueId
    messageCount · enqueuedTotal · discardedTotal
    isFull() · fillPercent()
  }
  class TopicSubscription {
    id · queueId · name · topicPattern
    status: active | inactive
    matchedTotal · lastMatchedAt
    matches(topic)
  }
  class TradingPartner {
    id · name · partnerType · standard
    identifierScheme · identifier · country
    contactName · contactEmail · agreements[] · active
  }
  IntegrationPackage "1" o-- "*" IntegrationFlow
  IntegrationPackage "1" o-- "*" MessageMapping
  IntegrationFlow "*" --> "0..1" MessageMapping
  IntegrationFlow "1" o-- "*" MessageLog
  MessageLog "0..1" --> "0..1" MessageLog : retryOf
  ApiProduct "*" --> "*" ApiProxy
  MessageQueue "1" o-- "*" TopicSubscription
  MessageQueue "*" --> "0..1" MessageQueue : dead message queue
```

Cross-cutting entities: Webhook, ServiceAccount, TenantEntry (plan, limits, origin), UserAccount, Role, LogEntry.
Every entity carries its tenant id.

## State machine — integration flow runtime

```mermaid
stateDiagram-v2
  [*] --> notDeployed
  notDeployed --> started : DeployFlow (mapping active)
  notDeployed --> error : DeployFlow (mapping missing or not active)
  started --> started : DeployFlow (new version)
  started --> error : DeployFlow (mapping deactivated)
  error --> started : DeployFlow (cause fixed)
  started --> notDeployed : UndeployFlow
  error --> notDeployed : UndeployFlow
  note right of notDeployed
    deprecated package or missing endpoint:
    the deployment is refused (no state change)
  end note
```

## State machine — message

```mermaid
stateDiagram-v2
  [*] --> completed : processed
  [*] --> failed : receiver or mapping failed (payload kept)
  failed --> retried : RetryMessage (a new message, attempt + 1)
  failed --> cancelled : CancelMessage (payload discarded)
  completed --> [*] : housekeeping after the retention
  retried --> [*]
  cancelled --> [*]
```

## Sequence — an application sends a message

```mermaid
sequenceDiagram
  participant App as Application (service account)
  participant REST as REST controller
  participant UC as ManageFlows use case
  participant RT as Runtime (domain)
  participant Repo as Repositories
  participant WD as WebhookDispatcher
  App->>REST: POST /flows/{id}/messages (X-Correlation-ID, body)
  REST->>UC: send(SendMessageCommand)
  UC->>Repo: flow, mapping, tenant quota, messages since 24 h
  alt flow not started or quota reached
    UC-->>REST: rule violation (422)
  else
    UC->>RT: processMessage(flow, mapping, payload)
    RT-->>UC: outcome (status, duration, error)
    UC->>Repo: save MessageLog (payload only if failed), flow counters
    UC->>Repo: audit log entry
    UC->>WD: message.completed | message.failed
    UC-->>REST: MessageLog
  end
  REST-->>App: 200 message (status, durationMs, error)
```

## Sequence — publish an event

```mermaid
sequenceDiagram
  participant Op as Operator / application
  participant UC as ManageQueues use case
  participant Repo as Repositories
  participant WD as WebhookDispatcher
  Op->>UC: PublishEvent(topic, payload)
  UC->>Repo: active subscriptions of the tenant
  loop every subscription whose pattern matches the topic
    UC->>Repo: its queue
    alt queue active and not full
      UC->>Repo: enqueue event
    else queue full
      UC->>WD: queue.full (once per publication)
      alt with dead message queue
        UC->>Repo: enqueue into the dead message queue
      else without
        UC->>Repo: count as discarded
      end
    else queue suspended or event too large
      UC->>Repo: count as discarded
    end
  end
  UC-->>Op: PublishResult (subscriptions, enqueued, deadLettered, discarded, queues)
```

## Frontend structure

```mermaid
flowchart TB
  C[Component.js<br/>login first, then the OData V4 model] --> App[App view<br/>ShellBar · SideNavigation]
  App --> H1[Search · SearchDialog]
  App --> H2[NotificationsPopover]
  App --> H3[HelpDialog]
  App --> H4[UserMenu · Profile · Settings · Password · language en/de]
  App --> P1[Overview]
  App --> P2[Design<br/>packages · flows · mappings]
  P2 --> P3[FlowDetail<br/>messages · configuration · runtime]
  App --> P4[Monitor]
  App --> P5[Apis<br/>proxies · products]
  App --> P6[EventMesh<br/>queues · subscriptions]
  App --> P7[Partners]
  App --> P8[Integration<br/>webhooks · accounts]
  App --> P9[Admin<br/>users · roles · tenants · audit log]
  B[BaseController<br/>generic dialogs · actions · navigation to search hits] -.-> P1 & P2 & P3 & P4 & P5 & P6 & P7 & P8 & P9
  M[model<br/>session · settings · notifications · models · dialogs · formatter] -.-> B
```

Every create and edit dialog is described once in `model/dialogs.js` (fragment, entity set or action, required
fields, payload builder) and opened by the generic handlers of the BaseController.

## Web console (`/ui`)

```mermaid
flowchart TB
  L[layout.dt<br/>left sidebar: navigation by scope · right sidebar: you, roles, rights, notifications, help] --> D[dashboard.dt]
  L --> PK[packages.dt] & FL[flows.dt] & MS[messages.dt + messages_table.dt]
  L --> AP[apis.dt] & EV[events.dt] & PT[partners.dt] & FI[files.dt + files_table.dt]
  L --> US[users.dt · user.dt] & RO[roles.dt · role.dt] & RI[rights.dt + rights_row.dt]
  WC[WebConsoleController<br/>session cookie · CSRF · flash · scope checks] --> L
  WP[WebPage<br/>t() en/de · can() · navigation()] -.-> L
  RI -- htmx POST /ui/rights/toggle --> WC
  WC --> P[IsuPorts<br/>flows · messages · queues · files · users · roles · …]
```

## Class diagram — file storage

```mermaid
classDiagram
  class StoredFile { TenantId tenantId; StoredFileId id; string name; string folder; string packageId; string description; string mimeType; long sizeBytes; string sha256; string uploadedBy; long uploadedAt; path() validate() }
  class IManageFiles { <<port>> upload() get() list() content() remove() folders() usage() }
  class IFileStorage { <<port>> put() find() read() list() remove() removeTenant() location() }
  class ManageFilesUseCase
  class MemoryFileStorage
  class FilesystemFileStorage
  IManageFiles <|.. ManageFilesUseCase
  ManageFilesUseCase --> IFileStorage
  ManageFilesUseCase --> IManagePackages : package check
  IFileStorage <|.. MemoryFileStorage
  IFileStorage <|.. FilesystemFileStorage
  IFileStorage --> StoredFile
  ManageTenantsUseCase --> IFileStorage : offboarding
```
