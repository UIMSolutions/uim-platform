# UML — Document Management Service (DMS integration)

Component, class and sequence diagrams of the document management service. Source: `backend/source/uim/platform/dms_integration/`.

## Components (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    OD[OData v4 engine<br/>odata/]
    REST[REST controllers<br/>http/]
    WEB[Web console /ui<br/>web/]
    CLI[CLI<br/>cli/]
    FIO[Fiori file server /app]
  end
  subgraph Ports
    DRV[DmsPorts<br/>driving: repositories, folders, documents,<br/>permissions, files, tenants, auth, users, roles,<br/>auditLog, statistics, notifications, search, housekeeping]
    REPO[driven: IContentRepositoryRepository, IFolderRepository,<br/>IDocumentRepository, IDocumentVersionRepository,<br/>IPermissionRepository, tenants, users, roles, logs]
    FST[driven: IFileStorage]
  end
  subgraph Application
    UC[ManageRepositoriesUseCase<br/>ManageFoldersUseCase<br/>ManageDocumentsUseCase<br/>ManagePermissionsUseCase<br/>tenants, users, roles, files]
    SVC[document access, Housekeeping, Statistics,<br/>Notifications, Search, DemoData]
  end
  subgraph Domain
    ENT[ContentRepository, Folder, Document,<br/>DocumentVersion, Permission,<br/>TenantEntry, User, Role, LogEntry]
    LC[lifecycle: nextDocumentStatus,<br/>requireEditable, checkRepository]
    MSG[messages en/de]
  end
  subgraph Persistence
    REP[StoreRepository-based repositories]
    ST[(memory · JSON file · SQLite · MongoDB)]
    FS[(content and file storage)]
  end
  subgraph Infrastructure
    CFG[configuration]
    SEC[security JWT/XSUAA, tenancy guard]
    WRK[housekeeping worker]
    MON[metrics, logging]
  end
  REST --> OD
  CLI --> OD
  WEB --> DRV
  OD --> DRV
  DRV --> UC
  DRV --> SVC
  UC --> ENT
  UC --> LC
  UC --> REPO
  UC --> FST
  SVC --> REPO
  REP -.implements.-> REPO
  REP --> ST
  FS -.implements.-> FST
  WRK --> SVC
  SEC --> OD
```

## Domain classes

```mermaid
classDiagram
  class ContentRepository {
    +RepositoryId id
    +string name
    +RepositoryType repositoryType
    +RepositoryStatus status
    +CmisVersion cmisVersion
    +string externalUrl
    +string externalRepositoryId
    +string technicalUser
    +bool versioningEnabled
    +bool encryptionEnabled
    +bool fullTextSearchEnabled
    +bool isDefault
    +long capacityLimitBytes
    +string[] allowedMimeTypes
    +SysTime lastCheckedAt
    +string lastError
    +writable() bool
    +allows(mime) bool
    +validate()
  }
  class Folder {
    +FolderId id
    +RepositoryId repositoryId
    +FolderId parentFolderId
    +string name
    +FolderType folderType
    +string path
    +int depth
    +bool inheritPermissions
    +bool isReadOnly
    +isSystem() bool
  }
  class Document {
    +DocumentId id
    +RepositoryId repositoryId
    +FolderId folderId
    +string name
    +DocumentType documentType
    +DocumentStatus status
    +Confidentiality confidentiality
    +string[] tags
    +string validFrom
    +string validTo
    +string fileName
    +string mimeType
    +long sizeBytes
    +StoredFileId contentFileId
    +int majorVersion
    +int minorVersion
    +int versionCount
    +UserId checkedOutBy
    +SysTime checkedOutAt
    +versionLabel() string
    +isCheckedOut() bool
    +isRestricted() bool
    +isExpiredAt(t) bool
    +advanceVersion(major)
  }
  class DocumentVersion {
    +DocumentVersionId id
    +DocumentId documentId
    +string versionLabel
    +bool isMajorVersion
    +string comment
    +string fileName
    +StoredFileId contentFileId
    +snapshotOf(doc, major, comment)$
  }
  class Permission {
    +PermissionId id
    +RepositoryId repositoryId
    +FolderId folderId
    +DocumentId documentId
    +PrincipalType principalType
    +string principalId
    +PermissionLevel level
    +string validTo
    +targetKind() string
    +appliesTo(caller, at) bool
    +isExpiredAt(t) bool
  }
  class TenantEntry {
    +string id
    +TenantPlan plan
    +TenantStatus status
    +long maxRepositories
    +long maxDocuments
    +long maxUsers
    +quota() TenantQuota
  }
  class DocumentStatus {
    <<enumeration>>
    draft
    active
    obsolete
    archived
  }
  class PermissionLevel {
    <<enumeration>>
    read
    write
    delete
    all
  }
  ContentRepository "1" o-- "0..*" Folder
  ContentRepository "1" o-- "0..*" Document
  Folder "0..1" --> "0..*" Folder : parentFolderId
  Folder "0..1" o-- "0..*" Document : folderId
  Document "1" *-- "0..*" DocumentVersion
  Document --> DocumentStatus
  Permission --> PermissionLevel
  Permission "0..*" --> "1" ContentRepository
  Permission "0..*" --> "0..1" Folder
  Permission "0..*" --> "0..1" Document
  TenantEntry "1" o-- "0..*" ContentRepository
```

## Use cases and ports

```mermaid
classDiagram
  class IManageRepositories {
    <<interface>>
    +create / update / remove
    +check(t, id, caller) RepositoryCheckResult
    +defaultRepository(t) RepositoryId
    +usedBytes(t, id) long
  }
  class IManageFolders {
    <<interface>>
    +create / update / remove
    +children(t, repository, folder, caller)
  }
  class IManageDocuments {
    <<interface>>
    +create / update / remove
    +setContent(t, id, ContentInput, caller)
    +content(t, id, caller) ContentResult
    +checkOut / cancelCheckOut(t, id, caller)
    +checkIn(t, id, CheckInInput, caller)
    +transition(t, id, DocumentAction, caller)
    +versions(t, id, caller)
    +versionContent(t, versionId, caller)
  }
  class IManagePermissions {
    <<interface>>
    +create / update / remove
    +ofTarget(t, kind, id, caller)
  }
  class ResourceInteractor~T~ {
    +create / PATCH / get / list / remove
    scopes, audit, Changes~T~
  }
  class ContentInteractor~T~ {
    +writableRepository()
    +folderIn()
  }
  class ManageRepositoriesUseCase
  class ManageFoldersUseCase
  class ManageDocumentsUseCase
  class ManagePermissionsUseCase
  class mayAccessDocument {
    <<service>>
    confidentiality, Manage,
    permissions of the folder chain
  }
  ResourceInteractor <|-- ContentInteractor
  ContentInteractor <|-- ManageRepositoriesUseCase
  ContentInteractor <|-- ManageFoldersUseCase
  ContentInteractor <|-- ManageDocumentsUseCase
  ContentInteractor <|-- ManagePermissionsUseCase
  IManageRepositories <|.. ManageRepositoriesUseCase
  IManageFolders <|.. ManageFoldersUseCase
  IManageDocuments <|.. ManageDocumentsUseCase
  IManagePermissions <|.. ManagePermissionsUseCase
  ManageDocumentsUseCase --> mayAccessDocument : visible()
  ManageDocumentsUseCase --> IFileStorage : content files
  ManageDocumentsUseCase --> IDocumentVersionRepository
  ManageRepositoriesUseCase --> IDocumentRepository : in use, usage
```

## Sequence: check in a document from the Fiori app

```mermaid
sequenceDiagram
  actor E as Editor
  participant UI as Fiori app (Documents)
  participant AR as Approuter
  participant API as REST / OData engine
  participant G as Tenant guard / JWT
  participant UC as ManageDocumentsUseCase
  participant D as lifecycle (domain)
  participant F as File storage
  participant R as Repositories
  E->>UI: Check Out
  UI->>API: POST /odata/v4/dms-integration/CheckOutDocument {id}
  API->>G: verify token, tenant active, scope Write
  API->>UC: checkOut(tenant, id, caller)
  UC->>R: save (checkedOutBy, checkedOutAt)
  E->>UI: Upload (working copy)
  UI->>API: PUT /api/v1/dms-integration/documents/{id}/content?fileName=…
  API->>UC: setContent(tenant, id, content, caller)
  UC->>R: repository: writable, MIME type, capacity
  UC->>F: store documents/{id}/… (replace the working copy)
  E->>UI: Check In (major, comment)
  UI->>API: POST CheckInDocument {id, major, comment}
  API->>UC: checkIn(tenant, id, input, caller)
  UC->>D: requireEditable (checked out by the caller)
  UC->>R: advanceVersion(major), DocumentVersion.snapshotOf, clear check-out
  UC->>R: audit log entry "document.checkedIn"
  UC-->>API: Document (versionLabel 2.0)
  API-->>UI: 200 document
  UI-->>E: toast "checked in as version 2.0", lists refreshed
```

## Sequence: read a confidential document

```mermaid
sequenceDiagram
  actor U as User
  participant UC as ManageDocumentsUseCase
  participant A as mayAccessDocument
  participant P as IPermissionRepository
  participant FR as IFolderRepository
  U->>UC: get(tenant, id, caller)
  UC->>A: document, caller, level read, now
  alt not restricted, or caller created it, or caller has Manage
    A-->>UC: allowed
  else confidential
    A->>P: permissions on the document
    A->>FR: folder chain (until inheritPermissions = false)
    A->>P: permissions on each folder and on the repository
    A-->>UC: allowed if one applies to the caller (user, role, scope, everyone), is not expired and has the level
  end
  UC-->>U: Document, or "not found"
```

## Sequence: housekeeping

```mermaid
sequenceDiagram
  participant W as Worker (every housekeepingIntervalSeconds)
  participant H as Housekeeping service
  participant RP as ManageRepositoriesUseCase
  participant DC as ManageDocumentsUseCase
  participant PM as ManagePermissionsUseCase
  participant L as Audit log
  loop each tenant
    W->>H: run(tenant)
    H->>RP: recheck connected repositories older than repositoryCheckSeconds
    RP-->>H: checked, failed (lastError)
    H->>DC: expire documents past validTo (active → obsolete)
    H->>PM: remove expired permissions
    H->>L: purge entries older than logRetentionDays
    H-->>W: HousekeepingResult {checkedRepositories, failedRepositories, expiredDocuments, expiredPermissions, logEntries}
  end
```

## Frontend structure

```mermaid
flowchart TB
  C[Component.js] --> APP[App view: ShellBar, SideNavigation]
  APP --> OV[Overview: KPIs, quotas, checked-out and recent documents]
  APP --> DO[Documents]
  APP --> FO[Folders]
  APP --> RE[Repositories]
  APP --> PE[Permissions]
  APP --> AD[Admin: users, roles, tenants, logs]
  APP --> HD[header fragments: Search, Notifications, UserMenu,<br/>Profile, Password, Settings, Help, Login]
  DO & FO & RE & PE -.extends.-> LC[ListController] -.extends.-> BC[BaseController]
  BC --> MD[model: models, dialogs, formatter, session, settings, notifications]
  RE --> RD[RepositoryDialog]
  FO --> FD[FolderDialog]
  DO --> DDg[DocumentDialog, UploadDialog, CheckInDialog]
  PE --> PD[PermissionDialog]
  BC --> DD[DetailsDialog: versions with download, permissions,<br/>check, upload, check-out / check-in, lifecycle, edit]
```
