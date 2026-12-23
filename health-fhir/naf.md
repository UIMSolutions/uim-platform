# NAF v4 Architecture Description — Health FHIR Service

Scope: the Health FHIR service of the UIM platform (backend, Fiori frontend, approuter) as deployed on SAP BTP, in containers or Kubernetes. The description follows the NATO Architecture Framework v4 grid; views that do not apply to a single service are left out.

## 1. NAF v4 grid mapping

| Viewpoint | Covered by |
|---|---|
| C1 Capability taxonomy, C2 Enterprise vision | section 2 |
| S1 Service taxonomy, S4 Service functions | section 3 |
| L2 Logical scenario, L4 Logical activities | section 4 |
| P1 Resource types, P2 Resource structure | sections 5 and 6 |
| L7 Logical data model | section 7 |
| A8 Standards | section 8 |
| Architecture decisions | section 9 |

## 2. Capability view

### C1 – Capability taxonomy

- **Patient administration**: register, find and change patients; identifiers, contact data, general practitioner, organization.
- **Clinical documentation**: encounters, conditions, observations (with abnormal and critical results) and prescriptions of a patient.
- **Master data management**: practitioners, organizations, medications (lot, expiry).
- **Interoperability**: exchange of the data as HL7 FHIR R4 resources (REST, Bundles, `$everything`).
- **Situational awareness**: key figures, critical results and expired medications as notifications, central search.
- **Tenant operation**: onboarding, plans and quotas, suspension and offboarding of tenants.
- **Identity and access**: users, roles and scopes, a rights matrix, login (built-in JWT or XSUAA), lockout, audit log.
- **Document management**: findings, letters, lab reports and images per tenant and patient in a file storage (checksum, folders, audited downloads).

### C2 – Enterprise vision

One service keeps the clinical data of many organizations strictly separated by tenant. Users work in a Fiori interface or in the server-rendered web console (tabler.io, htmx), both in English or German; other systems use the same data through the FHIR API, without a separate integration copy.

## 3. Service view

| Service | Interface | Consumers |
|---|---|---|
| FHIR R4 | `/fhir/R4` (JSON) | other clinical systems, integration platforms, the Fiori app (download of `$everything`) |
| OData v4 | `/odata/v4/health-fhir` | the Fiori app |
| REST | `/api/v1/health-fhir` | scripts, the Fiori header (search, notifications) |
| Authentication | `/auth/*` | the Fiori app (built-in login) |
| Web console | `/ui` (HTML, htmx) | clinicians and administrators in the browser |
| File storage | `/api/v1/health-fhir/files` | scripts, scanners, other systems (raw upload, download) |
| CLI | `uim-health-fhir-cli` | operators |
| Health | `/health` | platform probes |

### S4 – Service functions

- Validate a resource (FHIR rules such as con-4/con-5, one value per observation, one medication per prescription, references inside the tenant).
- Map an entity to FHIR JSON and back without losing unmapped elements.
- Search by FHIR parameters (string, token, date, reference, quantity, modifiers, `_sort`, `_count`).
- Compute key figures, notifications and search hits per tenant and caller.
- Enforce quotas of the plan and the scopes of the caller.
- Store, list, download and delete documents with checksum, MIME type and owner; remove them with the tenant.

## 4. Operational view

### L2 – Logical scenario

1. A clinician signs in (built-in login or XSUAA via the approuter) and lands on the overview.
2. A critical potassium result arrives through the FHIR API (`POST /fhir/R4/Observation`).
3. The bell shows a notification "Critical result"; it leads to the observations of the patient.
4. The clinician documents an encounter and a prescription on the patient page.
5. Another system reads the patient record with `GET /fhir/R4/Patient/{id}/$everything`.

### L4 – Logical activities

| Activity | Actor | Permission |
|---|---|---|
| Read patients, records and documents | Viewer and above | Read |
| Create and change patients and records, upload documents | Clinician | Write |
| Maintain master data, delete (also any document), demo data, housekeeping | DataSteward | Manage |
| Users, roles, rights matrix, audit log, tenants | Administrator | Admin |

## 5. Logical view (hexagonal layers)

| Layer | Content |
|---|---|
| Domain | entities (Patient, Practitioner, Organization, Encounter, Condition, Observation, Medication, MedicationRequest, Tenant, User, Role, LogEntry, StoredFile), FHIR code systems, rules, quotas, messages (en/de) |
| Ports | use cases (manage FHIR resources, tenants, files, housekeeping), repositories, file storage, clock |
| Application | use cases (also the file storage), FHIR mapping and search, notifications, search, statistics, demo data |
| Persistence | repositories over memory, JSON file, SQLite and MongoDB storages; file storage in memory or on the filesystem |
| Infrastructure | configuration (defaults → env → VCAP_SERVICES), security (JWT, XSUAA, tenancy guard), i18n, logging, workers (housekeeping) |
| Presentation | FHIR, OData v4, REST, auth and health controllers, web console (Diet templates, tabler.io, htmx; collapsible sidebars; en/de), Fiori file server, CLI |

## 6. Physical view

| Resource | SAP BTP | Container / Kubernetes |
|---|---|---|
| Backend | binary buildpack, 256 MB | image `uim-platform/health-fhir`, port 8097 |
| Frontend | static files of the approuter | served by the backend under `/app` |
| Approuter | `@sap/approuter`, XSUAA | — (built-in login) |
| Storage | MongoDB (bound service) | SQLite on the volume `/data`, or MongoDB |
| Documents | filesystem of the instance (not persistent: mount a volume) | `/data/files` on the volume |
| Configuration | user-provided service `health-fhir-config` | ConfigMap and Secret |

Several instances need MongoDB as shared storage.

## 7. Information view (L7)

- **Patient** 1 — n **Encounter**, **Condition**, **Observation**, **MedicationRequest** (`patientId`, fixed after the create).
- Records refer optionally to an **Encounter** of the same patient and to a **Practitioner**; a **MedicationRequest** refers to a **Medication** or names it as text.
- **Patient** → general practitioner (**Practitioner**) and **Organization**; **Organization** → part of **Organization**; **Medication** → manufacturer (**Organization**).
- **StoredFile** (metadata: name, folder, MIME type, size, SHA-256, uploader) → optionally a **Patient**; the bytes live in the file storage, not in the database.
- Every resource keeps its FHIR document (`content`), a revision (FHIR `versionId`, ETag) and the audit fields; every row belongs to one **Tenant**.

## 8. Standards (A8)

| Standard | Use |
|---|---|
| HL7 FHIR R4 (4.0.1) | resources, REST API, search, OperationOutcome, Bundle, CapabilityStatement |
| LOINC, SNOMED CT, ATC | codes of observations, conditions and medications (demo data, free in general) |
| HL7 v3 ActCode, ObservationInterpretation | encounter classes, interpretations |
| OData v4 | Fiori API |
| OAuth 2.0 / JWT (HS256, RS256) | built-in login, XSUAA |
| SAP Fiori 3 design | user interface |
| tabler.io, htmx | web console |

## 9. Architecture decisions

1. **One model, three APIs.** FHIR, OData and REST run through the same use cases, so validation, scopes, quotas and the audit log are the same.
2. **Lossless FHIR storage.** The service maps the elements it needs to attributes and keeps the complete FHIR document; unmapped elements survive a change through the UI.
3. **Tenant from the token.** No header or parameter selects a tenant (except in open mode for development).
4. **Clinical dates as text.** FHIR dates may be partial ("1964", "2014-06"); they are kept as given and not shifted by time zones.
5. **No history.** Revisions are counted (ETag, If-Match), older versions are not kept; vread is not offered.
6. **Server-rendered console next to Fiori.** The web console needs no build step and no JavaScript framework; it calls the same driving ports as the APIs and reads the rights from the roles at every request.
7. **Documents outside the database.** Files go through a driven port (memory or filesystem), so large binaries do not burden the document stores; offboarding removes them with the tenant.
