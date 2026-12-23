# FHIR R4 API

The service offers its resources as HL7 FHIR R4 (4.0.1) under `fhirPath` (default `/fhir/R4`), JSON only (`application/fhir+json` or `application/json`).

## Interactions

| Interaction | Request | Answer |
|---|---|---|
| capabilities | `GET /metadata` | CapabilityStatement (public) |
| search | `GET /{type}?…`, `POST /{type}/_search` | Bundle `searchset` with `self`, `next`, `previous` links |
| read | `GET /{type}/{id}` | the resource, `ETag: W/"<revision>"` |
| create | `POST /{type}` | 201, `Location`, `ETag` |
| update | `PUT /{type}/{id}` | 200, or 201 when the id is new; `If-Match` makes it conditional (412) |
| delete | `DELETE /{type}/{id}` | 204; 422 while the resource is still referenced; `If-Match` supported |
| everything | `GET /Patient/{id}/$everything` | Bundle with the patient and all records about them |

Types: Patient, Practitioner, Organization, Encounter, Condition, Observation, Medication, MedicationRequest. Errors are OperationOutcomes with one issue, in the language of `Accept-Language` (en, de).

Authentication, tenant and scopes are the ones of the other APIs: a bearer token of the built-in login or of XSUAA. Read needs `Read`, create and update need `Write` for clinical resources and patients and `Manage` for practitioners, organizations and medications; delete needs `Manage`.

## Search

| Type | Syntax |
|---|---|
| string | starts with, case and accents ignored; `:exact`, `:contains` |
| token | `code`, `system|code`, `|code`, `system|`; `:not` |
| date | `[eq|ne|gt|lt|ge|le|sa|eb|ap]YYYY[-MM[-DD[Thh:mm:ssZ]]]` |
| reference | `id` or `Type/id`; `:Type` |
| quantity | `[prefix]number[|system|code]` |
| all | `:missing=true|false`; `a,b` = or; a repeated parameter = and |

Result parameters: `_count` (0 or `_summary=count`: the total only), `_offset`, `_sort` (`-` descending). Unknown parameters are refused with 400 unless the request sends `Prefer: handling=lenient`. The parameters look into the complete document — every coding, name and identifier.

| Resource | Parameters (besides `_id`, `_lastUpdated`, `_tag`, `identifier`) |
|---|---|
| Patient | active, name, family, given, gender, birthdate, telecom, address, address-city, address-postalcode, address-state, address-country, general-practitioner, organization, death-date |
| Practitioner | active, name, family, given, gender, birthdate, telecom, address… |
| Organization | active, name, type, partof, address… |
| Encounter | patient, subject, status, class, type, date, participant, practitioner, service-provider, reason-code |
| Condition | patient, subject, clinical-status, verification-status, category, severity, code, encounter, onset-date, abatement-date, recorded-date |
| Observation | patient, subject, status, category, code, encounter, performer, date, value-quantity, value-concept, value-string, component-code |
| Medication | status, code, form, manufacturer, lot-number, expiration-date, ingredient-code |
| MedicationRequest | patient, subject, status, intent, priority, code, medication, encounter, requester, authoredon |

## Mapping

Each resource is stored with its complete FHIR document. The attributes the UI and OData use (name, status, codes, dates, value, references …) are read from it, and a change through the UI writes them back into it: elements the service does not map stay as they are.

- Dates keep their precision ("1964", "2014-06", "2026-12-21T10:00:00+01:00").
- References must point to resources of the same tenant (`Patient/erika`); the patient of a record cannot change.
- `meta.versionId` is the revision; `meta.lastUpdated` the time of the last change.
- An observation is **abnormal** by its interpretation (H, L, A, HH, LL, AA …) or — without one — outside the reference range, and **critical** with HH, LL or AA. Critical results of the last days raise a notification.

## Limits

- No history: `vread` and `_history` are not offered; only the current version is kept.
- No validation against profiles (e.g. national base profiles); the service checks the rules of its own model and a few FHIR invariants (con-4, con-5, one value per observation, one medication per prescription).
- Only local references (`Type/id`); absolute URLs, contained resources and `_include` are not resolved.
- Decimals are stored as numbers: trailing zeros are lost (`7.40` → `7.4`).
- Interpretations of components (e.g. of a blood pressure) do not count for critical results.
- Reads are not written to the audit log.
- No XML, no transactions or batches (`POST /` with a Bundle); the CLI `import` accepts a Bundle and creates or replaces its entries one by one.
