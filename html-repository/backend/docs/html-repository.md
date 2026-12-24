# Repository rules

These are the rules the domain layer (`domain/`) and the use cases (`application/usecases/`) enforce. Every violation answers with a message in the caller's language (English or German, `domain/exceptions/messages.d`).

## Values

| Value | Rule | Example |
| --- | --- | --- |
| Application name | 1–64 characters: letters, digits, `.`, `_`, `-`; starts with a letter or digit | `orders`, `hr-portal` |
| Version code | semantic version `MAJOR.MINOR.PATCH[-pre][+build]`, unique per application | `1.0.0`, `2.1.0-rc.1` |
| File path | relative, `/` separated, no `..`, no empty segment, no backslash; normalized (`/css//app.css` → `css/app.css`) | `index.html`, `i18n/i18n_de.properties` |
| Route source / target | starts with `/`, no trailing `/` (except `/`), segments of letters, digits, `.`, `-`, `_`; normalized (`orders/` → `/orders`) | `/orders`, `/` |
| Cache-Control | empty, or printable ASCII without quotes, at most 200 characters | `public, max-age=3600` |
| Host size limit | 1–102,400 MB (plan `app-host`) | `100` |

## App hosts

- Plan `app-host` holds content; plan `app-runtime` is a runtime consumer without own content. The plan is fixed after the create.
- The stored bytes of all files on the host never exceed the size limit: uploads, copies and deploys are checked.
- **Suspend** (Manage, with a reason): no content is served and nothing is deployed until **resume**. Applications and versions stay.
- A host with applications cannot be deleted. Suspending, deleting an application and offboarding a tenant purge the content cache of the tenant.

## Applications and versions

```text
draft ──deploy──▶ active ──(another deploy | undeploy)──▶ deprecated ──deploy (rollback)──▶ active
  │                                                         │
  └──archive──▶ archived ◀──────────────archive─────────────┘
```

- The application's host and name are fixed after the create.
- Only **drafts** are editable: upload, replace and delete files, change the entry point and the description. Released versions (active, deprecated, archived) are immutable.
- **Copy** creates a new draft with all files of any version and a new, unique version code.
- **Archive** works on drafts and deprecated versions only. The active version stays. Archived is final. The housekeeping removes archived versions and their files after `versionRetentionDays`.
- An application can only be deleted when it is not deployed. Its versions and files go with it, and so do its routes' references in notifications.

## Deploy, rollback, undeploy

A deploy (Deploy) switches the active version in one unit of work:

1. The version belongs to the application and is a draft or deprecated (deprecated → the operation is a **rollback**).
2. The blockers are checked in this order: the host is suspended (`rule.hostSuspended`), the version has no files (`rule.versionEmpty`), the entry point is missing (`rule.entryPointMissing`), the host would exceed its size limit (`rule.hostSizeLimit`).
3. The previously active version becomes deprecated, the new one active. The application records the active version, its code and the time.
4. A deployment record keeps the application, the previous and the new version, file count, bytes, operation, status and message.

A failed deploy changes nothing and is recorded with status `failed` and the reason; it is reported as a notification for 24 hours. An **undeploy** takes the active version down (it becomes deprecated) and stops the delivery. The housekeeping removes deployment records after `deploymentRetentionDays`.

## Files and archives

- The content type follows the extension (html, css, js, mjs, json, map, properties, svg, png, woff2, webmanifest, wasm …); unknown types are `application/octet-stream`. Uploading to an existing path replaces the file.
- A ZIP archive is extracted into a draft: folders, `__MACOSX/` and `.DS_Store` are skipped, and the common top folder (e.g. `dist/`) is stripped unless `root` names the folder to extract. At most 10,000 entries; the expanded size counts against `maxArchiveBytes`.
- Limits: `maxFileBytes` per file, `maxArchiveBytes` per archive, `maxTenantFileBytes` for all files of a tenant, and the size limit of the host.

## Routes

- A request path is matched against the enabled routes of the tenant: the **longest source** that is a prefix on a segment boundary wins, then the higher **priority**. `/` matches everything.
- The path after the source is appended to the target: source `/orders`, target `/` → `/orders/js/app.js` serves `js/app.js` of the application.
- Authentication `none` serves anonymously; `xsuaa` and `basic` need a token with Read unless the application is public.
- An enabled route whose application is not deployed is **broken** (notification, red in the UIs).

## Content delivery

| Step | Rule |
| --- | --- |
| Application | by name (`/content/<app>/…`) or by route (`/serve/…`); it must be deployed and its host active |
| Access | public applications and routes with authentication `none` are anonymous; otherwise 401 without a token, 403 without Read |
| Path | empty or ending in `/` → the entry point; unknown paths without an extension → the entry point (single page applications) |
| Caching | strong ETag from the SHA-256 hash; `If-None-Match` (also `*`, lists, weak validators) → 304 |
| Cache-Control | the route's value, else `no-cache` for the entry point, HTML and manifest.json, else `public, max-age=300` |
| Content cache | LRU in memory, keyed by tenant, version and path; entries above `contentCacheEntryBytes` are not cached |

## File storage

| Store | Contents | Use |
| --- | --- | --- |
| memory | in the process | tests |
| filesystem | `<fileDirectory>/<tenant>/<file id>`, replaced atomically by a rename | one instance with a persistent volume |
| mongodb | `hr.contents` and `hr.contentChunks` (1 MiB chunks), switched by generation | several instances, Cloud Foundry |

- A ZIP archive is checked as a whole (paths, file sizes, host and tenant limits) before its first file is stored.
- Several files of one upload are stored one after the other: if one is refused, the earlier ones stay.

## Notifications

| Kind | Priority | When |
| --- | --- | --- |
| deploymentFailed | high | a deploy failed in the last 24 hours |
| routeBroken | high | an enabled route points to an application that is not deployed |
| hostFull | medium | a host uses 80 % or more of its size limit |
| hostSuspended | low | a host is suspended |
| quota | medium | the tenant reached 80 % of a quota of its plan |
| lockedUser, failedLogins | high, medium | administrators only |
| change | low | changes of other users in the last 24 hours |

## Errors

| HTTP | Kind | Examples |
| --- | --- | --- |
| 400 | invalid | bad application name, version code, file path, route path, no ZIP archive |
| 401 | unauthorized | private content without a token, wrong password |
| 403 | forbidden | scope missing, the tenant registry outside the provider tenant |
| 404 | notFound | unknown object, no content at a path, application not deployed |
| 409 | conflict | name, version code or route source already taken |
| 413 | tooLarge | request above `maxRequestBytes` / the upload limits |
| 422 | ruleViolation | released version changed, deploy blocked, host has applications, quotas |
