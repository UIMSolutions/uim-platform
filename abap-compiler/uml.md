# UML — ABAP Compiler Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    OData[OData v4 controller<br/>AbapODataEngine]
    REST[AbapApiController<br/>/api/v1/abap]
    Auth[AuthController /auth]
    Health[AbapHealthController]
    Web[FrontendController /app]
    Console[WebConsoleController /ui<br/>tabler.io + htmx, en/de]
    CLI[CLI commands]
  end
  subgraph Application
    UC[ManageProgramsUseCase<br/>CompileUseCase<br/>ManageJobsUseCase<br/>Housekeeping, Tenants, Access]
    SVC[Notifications, Search,<br/>Statistics, DemoData]
  end
  subgraph Domain
    PIPE[CompilerPipeline<br/>Lexer → Parser → SemanticAnalyser → CodeGenerator]
    ENT[AbapProgram, CompilationJob,<br/>TenantEntry, UserAccount, Role, LogEntry]
    MSG[Messages en/de]
  end
  subgraph Ports
    DRV[AbapPorts]
    REPO[AbapRepositories]
  end
  subgraph Persistence
    REPOS[Document repositories + mappers]
    STORE[(memory / JSON / SQLite / MongoDB)]
  end
  subgraph Infrastructure
    CFG[Config] --- SEC[Security HS256/RS256] --- TEN[Tenant guard] --- I18N[Language]
    WRK[Housekeeping worker]
  end
  OData & REST & CLI & Console --> DRV
  UC --> FS[IFileStorage<br/>memory / filesystem]
  Auth --> DRV
  DRV --> UC & SVC
  UC --> PIPE & ENT
  UC --> REPO
  REPO --> REPOS --> STORE
  WRK --> DRV
```

## Class diagram — domain

```mermaid
classDiagram
  class AbapProgram {
    TenantId tenantId
    AbapProgramId id
    string name
    string title
    ProgramType programType
    string language
    string packageName
    string sourceCode
    CompileState compileState
    string lastJobId
    long errors
    long warnings
    long compilations
    sourceLines() size_t
    recordCompilation(jobId, success, errors, warnings, at)
    validate()
  }
  class CompilationJob {
    CompilationJobId id
    AbapProgramId programId
    CompilationStatus status
    bool checkOnly
    string sourceCode
    Diagnostic[] diagnostics
    string[] generatedCode
    long tokens
    long statements
    long durationMicros
    isAdHoc() bool
    complete(outcome, finished)
  }
  class Diagnostic {
    DiagnosticSeverity severity
    string code
    size_t line
    size_t column
    text(language) string
  }
  class CompilerPipeline {
    run(source, type, name, checkOnly) CompilationOutcome
  }
  class AbapLexer { tokenise(source) }
  class AbapParser { parse(tokens) }
  class SemanticAnalyser { analyse(statements, type) }
  class CodeGenerator { generate(statements, name) string[] }
  class TenantEntry {
    TenantPlan plan
    TenantStatus status
    long maxPrograms
    long maxCompilationsPerDay
    long maxUsers
    quota() TenantQuota
  }
  class UserAccount { string[] roles; string language; bool locked }
  class Role { string[] scopes; bool builtIn }
  AbapProgram "1" --> "*" CompilationJob : jobs
  CompilationJob "1" *-- "*" Diagnostic
  CompilerPipeline --> AbapLexer
  CompilerPipeline --> AbapParser
  CompilerPipeline --> SemanticAnalyser
  CompilerPipeline --> CodeGenerator
  UserAccount "*" --> "*" Role
  TenantEntry "1" --> "*" AbapProgram : tenantId
```

## Sequence — compile a program from the editor

```mermaid
sequenceDiagram
  actor Dev as Developer
  participant UI as ProgramDetail (Fiori)
  participant API as OData engine
  participant UC as CompileUseCase
  participant P as CompilerPipeline
  participant R as Repositories
  Dev->>UI: Ctrl+F3 (Compile)
  UI->>API: PATCH Programs('id') {sourceCode} (unsaved changes)
  API->>R: save program (compile state → notCompiled)
  UI->>API: POST Compile {programId}
  API->>UC: compile(CompileRequest) [scope Compile]
  UC->>R: daily quota (jobs since 24 h)
  UC->>P: run(source, type, name)
  P-->>UC: outcome (diagnostics, IR, figures)
  UC->>R: store job, program.recordCompilation(…), audit
  UC-->>API: job
  API-->>UI: job row (diagnostics in the UI language)
  UI-->>Dev: diagnostics tab, toast
```

## Sequence — login and tenant guard

```mermaid
sequenceDiagram
  participant B as Browser
  participant A as AuthController
  participant S as Security / tenant guard
  participant U as Users use case
  B->>A: POST /auth/login {user, password, tenant}
  A->>U: login (PBKDF2 check, lockout)
  U-->>A: token (HS256, scopes, tenant)
  B->>S: GET /odata/v4/abap/Programs (Bearer)
  S->>S: verify token, tenant active?, Accept-Language
  S-->>B: rows of the token's tenant only
```

## Frontend structure

```
frontend/
├── Component.js, manifest.json       routes: overview, programs, program/{id}/{tab}, jobs, job/{id}/{tab}, admin/{tab}
├── view/       App (ShellBar: search, notifications, help, avatar; side navigation)
│               Overview, Programs, ProgramDetail (CodeEditor type abap), Jobs, JobDetail, Admin
├── controller/ BaseController (navigation, dialogs, compiler, downloads), one controller per view
├── fragment/   Login, Password, Profile, Settings, UserMenu, Notifications, Search, Help,
│               ProgramDialog, CompileDialog, UserDialog, RoleDialog, TenantDialog
├── model/      models (KPIs, lists, templates, forms), dialogs, formatter, session, settings, notifications
├── i18n/       i18n.properties (en), i18n_de.properties (de)
├── localService/metadata.xml
└── test/       unit (QUnit), integration (OPA5)
```

## Class diagram — file storage and rights

```mermaid
classDiagram
  class StoredFile {
    TenantId tenantId
    StoredFileId id
    string name
    string folder
    string programId
    string mimeType
    long sizeBytes
    string sha256
    string uploadedBy
    path()
    validate()
  }
  class IManageFiles {
    <<interface>>
    upload(UploadFileCommand)
    get() list() content() remove()
    folders() usage()
  }
  class IFileStorage {
    <<interface>>
    put() find() read() list() remove() removeTenant()
  }
  IManageFiles <|.. ManageFilesUseCase
  IFileStorage <|.. MemoryFileStorage
  IFileStorage <|.. FilesystemFileStorage
  ManageFilesUseCase --> IFileStorage
  ManageFilesUseCase --> IManagePrograms : validates programId
  ManageTenantsUseCase --> IFileStorage : offboarding
  class WebConsoleController
  WebConsoleController --> WebPage : renders views/*.dt
  WebConsoleController ..> grantScope : rights matrix
  WebConsoleController ..> revokeScope : rights matrix
```

## Sequence — toggle a right in the matrix

```mermaid
sequenceDiagram
  actor Admin
  participant B as Browser (htmx)
  participant C as WebConsoleController
  participant R as ManageRolesUseCase
  Admin->>B: click a cell (role, scope)
  B->>C: POST /ui/rights/toggle (X-CSRF-Token)
  C->>C: CSRF + Admin check
  C->>R: get(role)
  C->>R: update(scopes = grantScope / revokeScope)
  R-->>C: role (normalized)
  C-->>B: rights_row.dt (or HX-Trigger abap-error)
  B-->>Admin: row swapped in place
```
