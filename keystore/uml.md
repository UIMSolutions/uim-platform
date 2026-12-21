# UML — Keystore Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    REST[http: KstApiController, AuthController, Health]
    OData[odata: KstODataEngine, $metadata, serializers]
    Web[web: frontend /app]
    CLI[cli: commands]
  end
  subgraph Application
    UC[use cases: ManageKeystores, ManageKeyEntries, ManageKeyPasswords,\nLookup, Tenants, Housekeeping, Users, Roles, Authentication]
    SV[services: Notifications, Search, Statistics, DemoData, Capabilities]
  end
  subgraph Domain
    E[entities, value types, enumerations, KeystoreException, messages en/de]
    DS[services: resolveKeystore, X.509 / keystore file reader]
  end
  subgraph Ports
    P1[driving: KstPorts]
    P2[driven: KstRepositories, ISecretCipher]
  end
  subgraph Infrastructure
    SEC[security: JWT, XSUAA, HmacSecretCipher, MasterKey]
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
  UC --> DS
  SV --> E
  UC --> P2
  SV --> P2
  REPO -. implements .-> P2
  SEC -. implements .-> P2
```

## Class diagram — domain entities

```mermaid
classDiagram
  class Keystore {
    +KeystoreId id
    +TenantId tenantId
    +string name
    +string description
    +KeystoreFormat format_
    +KeystoreLevel level
    +string accountId
    +string applicationId
    +string subscriptionId
    +string content «sealed»
    +string password «sealed»
    +string fingerprint
    +long sizeBytes
    +long fileEntries
    +KeystoreStatus status
    +long lookups
    +long lastLookupAt
    +owner() string
    +isActive() bool
    +visibleTo(account, application, subscription) bool
    +validate()
  }
  class KeyEntry {
    +KeyEntryId id
    +KeystoreId keystoreId «immutable»
    +string alias_
    +KeyEntryType entryType
    +EntryFormat format_
    +string content «sealed»
    +string keyAlgorithm
    +string subject
    +string issuer
    +string serialNumber
    +string fingerprint
    +long chainLength
    +long validFrom
    +long validTo
    +statusAt(now, warningDays) ValidityStatus
    +daysLeft(now) long
  }
  class KeyPassword {
    +KeyPasswordId id
    +string alias_
    +string accountId
    +string applicationId
    +KeystoreId keystoreId
    +string value «sealed»
    +long reads
    +long lastReadAt
    +owner() string
  }
  class TenantEntry {
    +TenantPlan plan
    +TenantStatus status
    +long maxKeystores
    +long maxEntries
    +long maxPasswords
    +quota() TenantQuota
  }
  class UserAccount
  class Role
  class LogEntry
  Keystore "1" *-- "0..*" KeyEntry : entries (cascade delete)
  KeyPassword "0..*" --> "0..1" Keystore : opens
  UserAccount "0..*" --> "1..*" Role
  class KeystoreFormat {
    <<enumeration>>
    p12
    jks
    jceks
    pem
  }
  class KeystoreLevel {
    <<enumeration>>
    account
    application
    subscription
  }
  class KeyEntryType {
    <<enumeration>>
    trustedCertificate
    certificate
    privateKey
    secretKey
  }
```

## Sequence — lookup

```mermaid
sequenceDiagram
  participant App as Application
  participant API as KstApiController
  participant Eng as KstODataEngine
  participant UC as LookupUseCase
  participant Res as resolveKeystore
  participant Repo as KeystoreRepository
  participant Ciph as HmacSecretCipher
  App->>API: GET /api/v1/keystore/resolve/client.p12?applicationId=shop&subscriptionId=acme
  API->>Eng: invoke ResolveKeystore
  Eng->>UC: resolve(LookupRequest)
  UC->>UC: require scope Lookup, account = tenant if empty
  UC->>Repo: findAll(tenant)
  UC->>Res: candidates, name, account, application, subscription
  Res-->>UC: keystore + steps (subscription found / application / account)
  alt not found
    UC->>UC: audit lookup.failed (warning)
    UC-->>App: 404
  else found
    UC->>Ciph: open(content), open(password), open(entry contents)
    UC->>Repo: save(lookups + 1, lastLookupAt)
    UC->>UC: audit lookup.done
    UC-->>App: {id, name, format, level, owner, content, password, entries, resolution}
  end
```

## Sequence — upload

```mermaid
sequenceDiagram
  participant UI as Fiori UI (KeystoreDialog)
  participant Eng as KstODataEngine
  participant UC as ManageKeystoresUseCase
  participant X as readKeystoreFile
  participant Ciph as HmacSecretCipher
  participant Repo as Repositories
  UI->>UI: FileUploader → PEM text or base64
  UI->>Eng: POST /Keystores {name, format, level, applicationId, content, password}
  Eng->>UC: create(CreateCommand)
  UC->>X: content, format
  X-->>UC: size, SHA-256, declared entries (or invalidKeystore)
  UC->>UC: unique name per level and owner, plan quota
  UC->>Ciph: seal(content), seal(password)
  UC->>Repo: save(keystore)
  opt format pem
    UC->>Repo: save(KeyEntry) for every certificate / private key block
  end
  UC-->>UI: row (hasPassword, owner, entryCount, validity; no file, no password)
```

## Frontend structure

```mermaid
flowchart TB
  Component --> App[App view: ShellBar search, notifications, help, user menu; SideNavigation]
  App --> Overview
  App --> Keystores
  Keystores --> KeystoreDetail[KeystoreDetail: entries, passwords, details, lookup]
  App --> Entries
  App --> Passwords
  App --> Admin[Admin: users, roles, tenants, audit log]
  BaseController --> Dialogs[KeystoreDialog, EntryDialog, KeyPasswordDialog, ReadPasswordDialog, LookupDialog]
  BaseController --> Models[models.js, dialogs.js, formatter.js, session.js, settings.js]
```
