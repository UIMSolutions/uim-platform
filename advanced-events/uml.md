# UML — Advanced Event Mesh Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    OData[OData v4 controller]
    REST[EventMeshApiController<br/>/api/v1/event-mesh]
    Auth[AuthController /auth]
    Web[FrontendController /app]
    Console[WebConsoleController /ui]
    CLI[CLI commands]
  end
  subgraph Ports
    DRV[EventMeshPorts]
    REPO[EventMeshRepositories]
    FS[IFileStorage]
  end
  subgraph Application
    UC[Manage… use cases<br/>MessagingUseCase<br/>HousekeepingUseCase<br/>AccessUseCase, ManageTenantsUseCase<br/>ManageFilesUseCase]
    SVC[Notifications, Search,<br/>Statistics, demo data]
  end
  subgraph Domain
    ENT[Entities]
    RULES[Topics, selectors,<br/>schemas, quotas, roles]
    MSG[Messages en/de]
  end
  subgraph Persistence
    REPOS[Repositories + mappers]
    STORE[(memory / JSON / SQLite / MongoDB)]
  end
  subgraph Infrastructure
    CFG[Configuration]
    SEC[Security, tenant guard]
    WRK[Housekeeping worker]
  end
  OData & REST & CLI & Auth & Console --> DRV
  SEC -.guards.-> OData & REST
  WRK --> DRV
  DRV --> UC & SVC
  UC & SVC --> ENT & RULES & MSG
  UC & SVC --> REPO
  REPO --> REPOS --> STORE
  UC --> FS --> FILES[(memory / filesystem)]
```

## Class diagram — domain

```mermaid
classDiagram
  class BrokerService { string name; BrokerServiceStatus status; long maxMessageSize; long maxQueueDepth }
  class EventQueue { string name; QueueStatus status; long maxRedeliveryCount; long maxTtl; accepts() bool; delivers() bool }
  class Topic { string topicString; TopicStatus status }
  class EventSubscription { string topicFilter; string selector; SubscriptionStatus status; long messageCount }
  class EventMessage {
    string publicationId
    string payload
    MessageStatus status
    MessagePriority priority
    long redeliveryCount
    deliver(now)
    acknowledge(now)
    returnToQueue(limit, reason) bool
    expire()
  }
  class EventSchema { string name; SchemaFormat format; SchemaStatus status; string schemaContent }
  class EventApplication { string[] publishTopics; string[] subscribeTopics }
  class MeshBridge { string[] topicSubscriptions; long maxTtl; forwards(topic) bool }
  class TenantEntry { TenantPlan plan; TenantStatus status }
  class StoredFile { string name; string folder; long sizeBytes; string sha256; string uploadedBy; path() string }
  class UserAccount { string[] roles; string language; bool locked }
  class Role { string[] scopes; bool builtIn }
  BrokerService "1" --> "*" EventQueue
  BrokerService "1" --> "*" Topic
  BrokerService "1" --> "*" EventSubscription
  BrokerService "1" --> "*" EventApplication
  MeshBridge --> BrokerService : source
  MeshBridge --> BrokerService : target
  Topic --> "0..1" EventSchema
  EventSubscription --> "0..1" EventQueue
  EventSubscription --> "0..1" EventApplication
  EventQueue --> "0..1" EventQueue : dead message queue
  EventQueue "0..1" --> "*" EventMessage
  EventSubscription "0..1" --> "*" EventMessage
  StoredFile "*" --> "0..1" BrokerService
  UserAccount "*" --> "*" Role
  TenantEntry "1" --> "*" BrokerService : tenantId
```

## Sequence — publish and consume

```mermaid
sequenceDiagram
  participant P as Publisher
  participant API as REST / OData
  participant M as MessagingUseCase
  participant R as Repositories
  participant C as Consumer
  P->>API: publish(topic, payload)
  API->>M: publish [scope Publish]
  M->>M: broker, topic, schema, size, permission, quota
  loop broker, then brokers behind active bridges
    M->>R: one copy per matching queue or subscription
  end
  M-->>P: delivered, rejected, brokers
  C->>API: receive(queue)
  API->>M: receive
  M->>R: next pending message → delivered
  M-->>C: message
  alt processed
    C->>API: acknowledge → acknowledged
  else failed
    C->>API: reject → pending, or dead message queue
  end
```

## Sequence — login and tenant guard

```mermaid
sequenceDiagram
  participant B as Browser
  participant A as AuthController
  participant S as Security / tenant guard
  B->>A: POST /auth/login {username, password, tenant}
  A->>A: PBKDF2 check, lockout, tenant active?
  A-->>B: JWT (scopes, tenant, language)
  B->>S: GET /odata/v4/event-mesh/Queues (Bearer)
  S->>S: verify token, tenant active?
  S-->>B: rows of the token's tenant only
```

## Sequence — console session and rights

```mermaid
sequenceDiagram
  participant B as Browser
  participant C as WebConsoleController
  participant U as IManageUsers
  B->>C: POST /ui/login (CSRF token)
  C-->>B: token in an HttpOnly cookie
  B->>C: GET or POST /ui/…
  C->>C: verify token, tenant active?
  C->>U: user, scopes of the roles now
  alt user deleted or locked
    C-->>B: to /ui/login
  else right missing
    C-->>B: 403 or an error message
  else
    C-->>B: page or htmx part
  end
```

## Frontend structure

```
frontend/
├── Component.js, manifest.json   routes: overview, brokers, queues, queues/{id}/{tab}, topics, subscriptions,
│                                 messages, schemas, applications, bridges, admin/{tab}
├── view/        App (ShellBar: search, notifications, help, avatar; side navigation), one view per route
├── controller/  BaseController (navigation, dialogs, messaging), ListController (filters, details), one per view
├── fragment/    Login, Password, Profile, Settings, UserMenu, Notifications, Search, Help, Publish, Details,
│                one dialog per maintained object
├── model/       models, dialogs, formatter, session, settings, notifications
├── i18n/        i18n.properties (en), i18n_de.properties (de)
├── localService/metadata.xml
└── test/        unit (QUnit), integration (OPA5)
```
