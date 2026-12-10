# UML — Destination Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    REST[http: ApiController, AuthController, Health]
    OData[odata: ODataEngine, $metadata, serializers]
    Web[web: frontend /app]
    CLI[cli: commands]
  end
  subgraph Application
    UC[use cases: ManageDestinations, ManageFragments, ManageCertificates,\nLookup, Tenants, Housekeeping, Users, Roles, Authentication]
    SV[services: TokenBroker, Notifications, Search, Statistics, DemoData, Capabilities]
  end
  subgraph Domain
    E[entities, value types, enumerations, DestinationException, messages en/de]
  end
  subgraph Ports
    P1[driving: DstPorts]
    P2[driven: DstRepositories, IHttpGateway, ISecretCipher]
  end
  subgraph Infrastructure
    SEC[security: JWT, XSUAA, HmacSecretCipher, MasterKey]
    CLT[clients: VibeHttpGateway]
    CFG[configuration, i18n, monitoring, workers]
  end
  subgraph Persistence
    REPO[repositories: memory | file | sqlite | mongodb]
  end
  REST --> P1
  OData --> P1
  CLI --> P1
  P1 --> UC
  UC --> SV
  UC --> E
  SV --> E
  UC --> P2
  SV --> P2
  REPO -. implements .-> P2
  SEC -. implements .-> P2
  CLT -. implements .-> P2
```

## Class diagram — domain entities

```mermaid
classDiagram
  class Destination {
    +DestinationId id
    +TenantId tenantId
    +string name
    +DestinationType destinationType
    +string url
    +ProxyType proxyType
    +string locationId
    +AuthenticationType authentication
    +string user
    +string password «sealed»
    +string clientId
    +string clientSecret «sealed»
    +string tokenServiceUrl
    +string tokenServiceUser
    +string tokenServicePassword «sealed»
    +CertificateId keyStoreId
    +CertificateId trustStoreId
    +DestinationLevel level
    +string serviceInstance
    +FragmentId[] fragments
    +string[] properties
    +DestinationStatus status
    +ConnectionStatus checkStatus
    +string checkMessage
    +long lookups
  }
  class Fragment {
    +FragmentId id
    +string name
    +string url, proxyType, authentication
    +string user, password «sealed»
    +string clientId, clientSecret «sealed»
    +string[] properties
    +overrides() string[]
  }
  class Certificate {
    +CertificateId id
    +string name
    +CertificateKind kind
    +CertificateFormat format
    +string content «sealed for keystores»
    +string password «sealed»
    +string subject, issuer, serialNumber, fingerprint
    +SysTime validFrom, validTo
  }
  class TenantEntry {
    +TenantId id
    +string name
    +TenantPlan plan
    +TenantStatus status
    +long maxDestinations, maxCertificates, maxFragments
  }
  class UserAccount {
    +UserId id
    +string displayName, email, language
    +string passwordHash
    +RoleId[] roles
    +bool locked
    +int failedLogins
  }
  class Role {
    +RoleId id
    +string name
    +Scope[] scopes
  }
  class LogEntry {
    +LogCategory category
    +LogSeverity severity
    +string eventType, subject, actor, message, details
  }
  Destination "*" --> "0..*" Fragment : fragments
  Destination "*" --> "0..1" Certificate : keyStore
  Destination "*" --> "0..1" Certificate : trustStore
  Fragment "*" --> "0..1" Certificate : keyStore / trustStore
  UserAccount "*" --> "1..*" Role
  TenantEntry "1" ..> "*" Destination : owns (tenantId)
```

## Sequence — find API

```mermaid
sequenceDiagram
  participant App as Application
  participant API as ApiController / ODataEngine
  participant L as LookupUseCase
  participant R as DstRepositories
  participant C as ISecretCipher
  participant T as TokenBroker
  participant H as IHttpGateway
  App->>API: GET /api/v1/destination/find/S4HANA_Sales (Lookup)
  API->>L: find(tenant, name, serviceInstance, fragment, userToken)
  L->>R: destinations.findAll(tenant)
  L->>L: select (instance level wins), require active
  L->>R: fragments, certificates
  L->>C: open sealed secrets
  L->>L: merge fragments (fragment wins)
  L->>T: tokens(configuration, userToken)
  alt OAuth2 and not cached
    T->>H: POST tokenServiceUrl (form)
    H-->>T: access_token, expires_in
  end
  T-->>L: authTokens
  L->>R: count lookup, audit lookup.done
  L-->>API: LookupResult
  API-->>App: {owner, destinationConfiguration, authTokens, certificates}
```

## Sequence — connection check

```mermaid
sequenceDiagram
  participant UI as Fiori UI
  participant D as ManageDestinationsUseCase
  participant H as IHttpGateway
  UI->>D: CheckConnection(id) (Manage)
  D->>D: configuration complete? (credentials, keystore, location id)
  alt HTTP, Internet, allowOutbound
    D->>H: HEAD/GET url (timeout)
    H-->>D: status
  end
  D->>D: ok | warning | failed + encoded message
  D-->>UI: Destination (checkStatus, checkMessage in the UI language)
```

## Frontend structure

```mermaid
flowchart TD
  C[Component.js: login, OData V4 model, router] --> App[App view: ShellBar, search, notifications, help, user menu, side navigation]
  App --> O[Overview: KPIs, quotas, attention lists]
  App --> D[Destinations: filters, CRUD, check, lookup, import / export]
  D --> DD[DestinationDetail: configuration, properties, find API]
  App --> F[Fragments]
  App --> CE[Certificates: upload PEM / binary]
  App --> A[Admin: users, roles, tenants, audit log]
  B[BaseController: dialogs, actions, navigation] -.-> O & D & DD & F & CE & A
  M[model: models, dialogs, formatter, session, settings, notifications] -.-> B
```
