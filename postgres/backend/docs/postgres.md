# Rules and state machines

The rules the service enforces. They live in the domain (`domain/entities/`, `domain/enumerations/postgres.d`) and in the use cases (`application/usecases/`). REST, OData and the CLI go through the same use cases, so the rules and their messages (English and German) are the same in every channel.

## Values

| Value | Rule |
|---|---|
| Name | plans and instances: unique in the tenant; bindings: unique among those of the instance that have not ended; ignoring case |
| Memory, storage | 1–4,096 GB, 5–65,536 GB, and at most those of the plan |
| Host | required while the instance is active |
| Database, database user, schema | SQL names |
| Database roles | readonly, readwrite, admin, replication; at least one |
| Backup window, retention | `04:00-05:00` (UTC), 1–35 days |
| Maintenance | start hour 0–23 (UTC), 1–8 hours |
| Connections | 10–100,000, and at most those of the plan |
| Work memory | 64–2,097,151 KB |
| Shared buffers | from 16 MB up to the memory of the instance |
| Audit log | DDL, DML, ROLE, READ, WRITE, FUNCTION, MISC |

An instance has at most one backup policy, one maintenance window and one set of engine settings. The instance of everything that belongs to it is fixed after the create, as are the hyperscaler and region of an instance, the application of a binding and the name of an extension.

## State machines

The operations and a change of `status` follow the same transitions. Everything else is refused.

| Resource | From | To |
|---|---|---|
| Instance | provisioning | active, failed |
| | active | updating, stopped, failed |
| | updating | active, failed |
| | stopped | active, failed |
| | failed | provisioning, active, stopped |
| Binding | active | revoked, expired, failed |
| | expired, failed | active, revoked |
| | revoked | (final) |
| Database user | active | inactive, locked |
| | inactive | active, locked |
| | locked | active, inactive |
| Extension | enabled | disabled, failed |
| | disabled | enabled, failed |
| | failed | enabled, disabled |
| Backup policy | enabled, succeeded, failed | running, disabled |
| | running | succeeded, failed |
| | disabled | enabled |
| Maintenance window | scheduled | in_progress, cancelled |
| | in_progress | completed, scheduled |
| | completed | scheduled, in_progress, cancelled |
| | cancelled | scheduled |

## Effects

- Creating or reactivating **bindings**, running **backups**, starting **maintenance** and switching **extensions** need an active instance.
- The storage of an **instance** cannot shrink and its engine version cannot go down. SSL cannot be switched off while bindings require it.
- An **instance** cannot be deleted while bindings are active. Deleting it removes everything that belongs to it.
- A **plan** cannot be deleted while instances use it, nor made smaller than they need. Premium plans support several zones. Plans that are not available take no new instances.
- A **binding** gets a generated database user. With require, verify-ca or verify-full its instance needs SSL. It is reported 7 days before it expires.
- Recording a **backup** plans the next one. It is overdue one day after its planned time.
- Completing a **maintenance** plans the next one a week later at the latest.

## Housekeeping

The worker (every `housekeepingIntervalSeconds`), `POST /housekeeping` and the CLI

- end the active bindings past their expiry,
- remove bindings that ended more than `bindingRetentionDays` ago,
- move missed maintenance windows to their next date,
- remove audit log entries older than `logRetentionDays`.
