# Compositions

A composition run turns the source records of the enabled data products into one customer profile per customer. It takes milliseconds for thousands of records, so the request that starts it returns the finished run. A run **replaces** all profiles of the tenant.

```
POST /api/v1/datasphere-composer/composition-runs   {"name": "Nightly", "dataProductIds": "bp, accounts"}
POST /odata/v4/datasphere-composer/StartRun         (same parameters)
uim-datasphere-composer-cli compose --name=Nightly --products=bp,accounts
```

Without `dataProductIds` the run takes every enabled data product. The plan of the tenant limits the runs per day.

## 1. Plan and check

`GET /api/v1/datasphere-composer/check` (or the action `CheckComposition`) runs the same planning without composing. Errors stop a run: it is saved as `failed` with its findings. Warnings are recorded with the run.

| Code | Severity | Object | Meaning |
|---|---|---|---|
| noProducts | error | product | no data product can take part (enabled, active, with an active provider and a source configuration) |
| noRules | error | rule | there is no active unification rule |
| unknownProduct | error | product | a requested data product does not exist |
| productInactive | warning | product | the data product is disabled or not active and is left out |
| providerInactive | warning | product | the provider of the data product is not active; the data product is left out |
| productWithoutConfig | warning | product | the data product has no source configuration and is left out |
| configDisabled | warning | config | the source configuration is disabled |
| configWithoutMappings | warning | config | the source configuration has no active attribute mapping |
| emptyProduct | warning | product | the data product has no records |
| ruleAttributeUnmapped | warning | rule | no source supplies an identifier of the rule |
| unknownRule | warning | config | identifier mappings refer to a rule that does not exist |

Findings are stored as code and arguments. The text is rendered in the language of the reader.

## 2. Map

Every record of a data product in the plan is mapped onto the 13 profile attributes:

`externalId, firstName, lastName, fullName, email, phone, street, city, postalCode, country, countryCode, birthDate, company`

1. The active **attribute mappings** in their `sortOrder`. The transformation applies first:

   | Transformation | Result |
   |---|---|
   | none, trim | the value, trimmed |
   | upper, lower | the value in upper or lower case |
   | toString, toNumber | the value as text or number |
   | toDate | the date part of a timestamp (YYYY-MM-DD) |
   | digits | only the digits (phone numbers) |
   | prefix, suffix | the parameter in front of or after the value |

   Several mappings onto the same profile attribute are joined with their delimiter (default: one space). For example, `Street` and `HouseNumber` become `Unter den Linden 5`.
2. **Identifier mappings** of the source configuration fill identifiers that are still empty:

   ```json
   [{"ruleId": "email", "ruleAttributeName": "email", "sourceAttributeName": "mail", "transformationType": "lower"}]
   ```
3. `fullName` is made from `firstName` and `lastName` when no mapping supplies it.
4. The **timestamp** of a record comes from `timestampField` in `timestampFormat`: iso, unixSeconds, unixMillis, microsoftJson (`/Date(…)/`) or custom (`timestampPattern` documents it, and the value is read as ISO).

Rules listed in `disabledRuleIds` do not apply to the records of that data product.

## 3. Match

The active rules apply in the order of their `priority` (small first). The identifiers of a rule are normalized:

| Identifier | Normalization |
|---|---|
| email | trimmed, lower case |
| phone | only the digits |
| others | trimmed, lower case, single spaces |

A record without a value for one of the identifiers does not take part in that rule.

- **Deterministic**: records with equal normalized values match.
- **Probabilistic**: records match when the similarity reaches `matchThreshold` percent. The similarity is `(longest − Levenshtein distance) / longest`. Only values that start with the same character are compared, and a block of more than 2,000 values is skipped.

A rule with `triggerMerge` off does not join records. It still guards (see below).

## 4. Merge and guard

Matches join records with union-find. Before two groups are joined, the guard rules are checked: these are rules with `unique` or `preventMerge`.

- **preventMerge**: if both groups have values for the identifiers of the rule and none of them are equal, the merge is refused.
- **unique**: in addition, each group may have only one value, and the two values must be equal.

Every refused merge is counted in `preventedMerges`. For example, the demo rule `email` is unique. Two people who share a phone number but have different e-mail addresses stay two profiles.

## 5. Survivorship

For every attribute, the profile takes the value of the best record that has one:

1. the better **quality rank** of its source configuration: critical, high, medium, low, minimal;
2. then the **newer** record (timestamp);
3. then the record ID.

The profile ID is `p` followed by the first 15 hexadecimal digits of the SHA-1 of the best record's ID. It stays the same from run to run as long as that record is the best one.

## 6. Result

| Member of the run | |
|---|---|
| status | completed or failed |
| totalInputRecords, processedRecords, failedRecords | records in the plan |
| createdProfiles, mergedProfiles | profiles, and those made of more than one record |
| matches, preventedMerges | joins by the rules, merges refused by guard rules |
| mergeRatePercent | share of records that were merged into another one |
| findings, runLog | the check and the steps of the run |

The profiles are written in one batch. Housekeeping removes runs after `runRetentionDays`, except the latest successful run.

## Ingest

```
POST /api/v1/datasphere-composer/data-products/bp/ingest
{"externalIdAttribute": "id", "records": [{"id": "4711", "mail": "anna@example.com", "first": "Anna", "last": "Schmidt"}]}
```

At most 10,000 records per call. A record whose external ID is already known in the data product is replaced. Without `externalIdAttribute`, every record is new. The CLI reads a file or standard input: `uim-datasphere-composer-cli ingest bp records.json --key=id`.
