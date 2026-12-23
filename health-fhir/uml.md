# UML — Health FHIR Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Clients
    UI[Fiori app]
    WEB[Browser: web console]
    EXT[FHIR client]
    CLI[CLI]
  end
  subgraph Presentation
    FHIRC[FHIR controller /fhir/R4]
    ODATA[OData v4 /odata/v4/health-fhir]
    REST[REST /api/v1/health-fhir]
    AUTH[Auth /auth]
    CON[Web console /ui<br/>Diet + tabler.io + htmx]
  end
  subgraph Application
    UC[ManageFhirUseCase per resource]
    MAP[FHIR mapping and search]
    SVC[notifications, search, statistics, demo data]
    TEN[tenants, users, roles, housekeeping]
    FIL[ManageFilesUseCase]
  end
  subgraph Domain
    ENT[entities, code systems, rules, quotas]
  end
  subgraph Persistence
    REPO[repositories]
    ST[(memory / file / SQLite / MongoDB)]
    FS[(file storage: memory / filesystem)]
  end
  UI --> ODATA & REST & AUTH & FHIRC
  EXT --> FHIRC
  CLI --> UC
  FHIRC --> MAP --> UC
  ODATA --> UC
  REST --> ODATA
  UC --> ENT
  UC --> REPO --> ST
  SVC --> REPO
  TEN --> REPO
  WEB --> CON
  CON --> UC & SVC & TEN & FIL
  REST --> FIL
  FIL --> FS
  TEN --> FS
```

## Class diagram — domain

```mermaid
classDiagram
  class Patient {
    id, family, givenNames, prefix
    gender, birthDate, active
    identifier, identifierSystem
    phone, email, address
    generalPractitionerId, organizationId
  }
  class Practitioner { id, name, gender, qualification, identifier, active }
  class Organization { id, name, organizationType, partOfId, identifier, active }
  class Medication { id, name, status, code, form, ingredient, manufacturerId, lotNumber, expiresAt; expired() }
  class Encounter { id, status, encounterClass, encounterType, startsAt, endsAt, reason; open() }
  class Condition { id, clinicalStatus, verificationStatus, category, severity, code, name, onsetAt, abatementAt; isActive() }
  class Observation { id, status, category, code, name, effectiveAt, value, unit, valueText, interpretation, referenceLow, referenceHigh; isAbnormal(); isCritical() }
  class MedicationRequest { id, status, intent, priority, doNotPerform, medicationId, medicationText, dosage, authoredAt }
  class FhirDocument { content (FHIR JSON), revision }
  Patient "1" <-- "*" Encounter : subject
  Patient "1" <-- "*" Condition : subject
  Patient "1" <-- "*" Observation : subject
  Patient "1" <-- "*" MedicationRequest : subject
  Encounter "0..1" <-- "*" Condition
  Encounter "0..1" <-- "*" Observation
  Encounter "0..1" <-- "*" MedicationRequest
  Practitioner "0..1" <-- "*" Patient : general practitioner
  Organization "0..1" <-- "*" Patient : managing organization
  Organization "0..1" <-- "*" Organization : part of
  Organization "0..1" <-- "*" Medication : manufacturer
  Medication "0..1" <-- "*" MedicationRequest
  class StoredFile { id, name, folder, patientId, mimeType, sizeBytes, sha256, uploadedBy, uploadedAt; path() }
  Patient "0..1" <-- "*" StoredFile : documents
  FhirDocument <|-- Patient
  FhirDocument <|-- Observation
```

Every entity also has `tenantId` and the audit fields (`createdAt`, `createdBy`, `updatedAt`, `updatedBy`).

## State diagram — encounter

```mermaid
stateDiagram-v2
  [*] --> planned
  planned --> arrived
  arrived --> triaged
  triaged --> in_progress
  arrived --> in_progress
  in_progress --> onleave
  onleave --> in_progress
  in_progress --> finished
  planned --> cancelled
  finished --> [*]
  cancelled --> [*]
  note right of in_progress: open = not finished, cancelled or entered-in-error
```

## Sequence — critical result through the FHIR API

```mermaid
sequenceDiagram
  participant L as Laboratory system
  participant F as FHIR controller
  participant G as Tenancy guard
  participant U as ManageFhirUseCase!Observation
  participant R as Repository
  participant N as Notifications
  participant UI as Fiori app
  L->>F: POST /fhir/R4/Observation (Bearer token)
  F->>G: tenant and scopes from the token
  G-->>F: tenant active, caller has Write
  F->>F: FHIR JSON → entity (mapping), keep the document
  F->>U: create(tenant, caller, observation)
  U->>U: validate, references in the tenant, quota of the plan
  U->>R: save; audit log entry (clinical)
  U-->>F: entity with revision 1
  F-->>L: 201 Created, Location, ETag W/"1"
  UI->>N: GET /api/v1/health-fhir/notifications (polling)
  N->>R: observations with HH/LL/AA of the last days
  N-->>UI: "Critical result: patient" (in the UI language)
```

## Sequence — request of a tenant user

```mermaid
sequenceDiagram
  participant B as Browser
  participant A as /auth
  participant O as OData engine
  participant G as Tenancy guard
  B->>A: POST /auth/login {username, password, tenant}
  A-->>B: access_token (tenant, scopes)
  B->>O: GET /odata/v4/health-fhir/Patients (Bearer)
  O->>G: tenant of the token active?
  G-->>O: yes (suspended: 403)
  O-->>B: patients of this tenant only
```

## Sequence — upload a document in the web console

```mermaid
sequenceDiagram
  actor C as Clinician
  participant W as WebConsoleController (/ui)
  participant U as ManageFilesUseCase
  participant P as ManageFhirUseCase<Patient>
  participant S as IFileStorage
  participant A as Audit trail
  C->>W: POST /ui/patients/{id}/files (multipart, _csrf)
  W->>W: CSRF check, rights from the roles of now
  W->>U: upload(UploadFileCommand)
  U->>U: require Write, size, name, folder, UTF-8
  U->>P: get(patientId) (404 if unknown)
  U->>S: put(metadata + SHA-256, bytes)
  U->>A: file.uploaded (category files)
  W-->>C: 302 /ui/patients/{id}#documents + flash message
```

## Web console layout

```mermaid
flowchart LR
  L["Left sidebar<br/>navigation by rights<br/>collapsible (Alt+[)"] --- M["Content<br/>header: search, language, user<br/>page, flash, htmx partials"] --- R["Right sidebar<br/>user, roles, rights,<br/>notifications, help<br/>collapsible (Alt+])"]
```
