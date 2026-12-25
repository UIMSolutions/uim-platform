# Architecture blueprint: Snowflake Connect with a Tabler web console

## Overview

This document extends the vibed-ch-architecture specification (vibe.d 0.10.7, clean hexagonal architecture, tabler.io frontend) with five features and applies it to the Snowflake Connect service. It is the reference for the implementation. Nothing described as "new" exists in this service yet.

The five features:

- a collapsible left sidebar (navigation)
- a collapsible right sidebar (context)
- roles and rights with an admin web interface
- file storage
- an English and German web interface

What stays as it is:

- the layers and their dependencies: domain, ports, application, persistence, infrastructure, presentation
- the Snowflake domain with its state machines and rules (see snowflake.md)
- REST, OData v4, the CLI, the Fiori app under /app, and both login modes (built-in JWT and XSUAA)
- the four rights Read, Operate, Manage and Admin, and the four built-in roles
- configuration: config/default.json, then SNOWFLAKE_* variables, then VCAP_SERVICES

The main decisions:

- The new interface is a server-rendered web console under /ui, next to the Fiori app. It uses Diet templates, Tabler and htmx.
- The rights model is extended by rules, not by new scopes. XSUAA, the REST API and existing tokens keep working unchanged.
- File metadata is stored in the document store, file contents behind a separate storage port.
- Texts of the console are compiled into the program, as the business messages already are.
- Every upload is scanned for malware before it is stored. Without a clean result, nothing is stored.
- The service delivers Tabler, its icons and htmx itself. The browser loads nothing from other servers.

The sibling project advanced-events has a working console of this kind. Use its presentation/web, views and file storage as a starting point. Where this document differs from it, this document applies.

## Updated Architecture

### Structure

The specification's source/uim/myapp is source/uim/platform/snowflake here. Paths below are relative to backend/. New or changed parts:

    views/                                  new: Diet templates (compiled in)
    public/                                 new: Tabler, icons, htmx, own CSS and JavaScript
    source/uim/platform/snowflake/
      domain/entities/stored_file.d         new: file metadata and its rules
      domain/enumerations/                  + FileVisibility
      domain/services/quotas.d              + storage quota
      domain/exceptions/messages.d          + file messages (en, de)
      ports/usecases/files.d                new: IManageFiles
      ports/repositories/repositories.d     + files
      ports/storages/files.d                new: IFileStorage (contents only)
      ports/gateways/malware.d              new: IMalwareScanner
      application/usecases/files.d          new: ManageFilesUseCase
      persistence/storages/files.d          new: memory and filesystem adapters
      persistence/records, mappers          + collection snowflake.files
      infrastructure/clients/malware.d      new: client of the malware-scanning service
      infrastructure/container.d            + wiring
      infrastructure/configuration/         + new settings
      presentation/web/console.d            new: routes and pages
      presentation/web/page.d               new: view model of every page
      presentation/web/i18n.d               new: console texts (en, de)
      presentation/http/controllers/        + REST for files

dub.sdl needs stringImportPaths "views". The public directory is an addition to the directory structure of the specification.

### Static files of the console

- public/ contains fixed versions of Tabler, the Tabler icons and htmx, each in a directory with its version, plus their licence files. Start with the versions advanced-events uses: Tabler 1.0.0, icons 3.19.0, htmx 2.0.4.
- The files are committed to the repository. The build downloads nothing.
- The console serves them under /ui/assets without a login, because the login page needs them. The approuter route for /ui covers them too.
- Files in versioned directories may be cached for a year. Own CSS and JavaScript get the service version as a query parameter.
- Dockerfile, Containerfile and mta.yaml must copy public/ next to the program.
- The advanced-events templates load these files from a CDN and use inline scripts. Change both when taking them over.

### How the console fits in

- It is a driving adapter, like REST and the CLI. It calls the ports in SnowflakePorts and contains no business rules.
- It returns whole pages for normal requests and only the changed part for htmx requests.
- Changes follow Post/Redirect/Get and show their result as a message on the next page.

One gap must be closed. The OData engine checks the read right for REST and OData. The use cases check rights when writing, but get and list do not, and the user administration (IManageUsers) checks none. The console bypasses the engine, so:

- every page checks its right before it loads data
- every action checks its right before it calls a port
- a test calls every console route with every built-in role

### Request flow

1. Logging, language and tenant guard run as today.
2. The console reads the token from the Authorization header (approuter) or from its own cookie (built-in login).
3. It resolves tenant, user and rights, and checks that the tenant is active. The existing tenant guard only sees the header, so the console must repeat this check for cookie logins.
4. It determines the language.
5. It checks the CSRF token of every state-changing request.
6. It checks the right, calls the port and renders the page.

### Pages for the Snowflake features

- Dashboard: key figures, waiting requests, running warehouses with credits per hour (Read)
- Accounts, and one page per account with its connectors, warehouses, databases, shares, Snowflake roles and files (Read)
- Provisioning requests: create and cancel own (Operate); process, complete and fail (Manage)
- Connectors: enroll, revoke (Manage)
- Warehouses: start, suspend (Operate); create, change (Manage)
- Databases: drop, restore (Manage)
- Data product shares: synchronize (Operate); revoke (Manage)
- Snowflake roles: privileges inside an account (Read; changes need Manage)
- Tenants: only in the provider tenant (Admin)

As today, the service records states. It does not call Snowflake or SAP Business Data Cloud.

## Collapsible Left Sidebar

### Purpose

Main navigation. It has two states on desktop: expanded (icon and text) and collapsed (icons with tooltips). Below 992 px it becomes the Tabler menu behind a button.

### Content

- Overview: Dashboard
- Snowflake: Accounts, Requests, Connectors, Warehouses, Databases, Shares, Snowflake roles
- Documents: Files
- Access management (Admin): Users, Roles, Rights matrix, Audit log, Tenants
- Link to the Fiori app: /app/index.html locally, /index.html behind the approuter

### Frontend

- views/layout.dt contains the sidebar; every page extends this layout.
- Toggles: a button in the sidebar footer, a button in the header, and Alt+[.
- The state is a CSS class on the html element, stored in localStorage under sf.left.
- A small script in the page head applies the stored state before the first paint, so the page does not jump.
- The button carries aria-expanded and aria-controls. Its label changes with the state and comes from the text catalog.

### Backend and data model

- page.d builds the navigation from a list of entries: address, icon, text key and required right. Entries without the right, and groups without entries, are left out.
- Hiding an entry is a convenience, not protection. The page behind it checks the right again.
- No data model change: the state belongs to the browser, not to the user profile.

## Collapsible Right Sidebar

### Purpose

Context for the current page without leaving it. It is open or closed; closed takes no space. Below 992 px it starts closed and opens over the content.

### Content, from top to bottom

- Details of the selected item, for example a file or a warehouse (only on pages that offer it)
- The user, the tenant, their roles and rights
- Notifications from the existing notification service
- Help for the current page

### Frontend

- The layout has a panel block that pages can fill with details.
- Selecting a row loads its details with htmx into #panel-detail and opens the sidebar.
- Notifications load after the page and refresh every 60 seconds, through GET /ui/panel/notifications.
- Toggles: a button in the header, a close button, Alt+], and Escape on small screens. State: localStorage key sf.right.

### Backend and data model

- Detail routes such as /ui/panel/files/{id} return HTML fragments and check rights like full pages.
- An expired session answers htmx requests with HX-Redirect. Otherwise the login page would appear inside the sidebar.
- No data model change.

### Working together with the left sidebar

- Both sidebars are independent and use separate classes and keys.
- Between 992 and 1200 px, opening the right sidebar overlays the content instead of shrinking it, so tables stay usable.
- On small screens only one is open at a time.

## Role and Rights Management

### Permission model

A user has roles, a role has rights, and a user's rights are the union over their roles. All of this exists. The rights and what they imply:

- Read: view accounts, everything in them, requests and key figures
- Operate: start and suspend warehouses, synchronize shares, create and cancel own requests; includes Read
- Manage: maintain accounts and everything in them, process requests; includes Operate
- Admin: users, roles, audit log, tenants; includes Read, but not Operate or Manage

Built-in roles:

- Viewer: Read
- DataOperator: Read, Operate
- AccountManager: Read, Operate, Manage
- Administrator: all four

Administrators can add their own roles, for example an Auditor with Read and Admin. Built-in roles cannot be deleted, and Administrator always keeps every right.

Beyond the rights there are two kinds of rules, checked in the use cases:

- Ownership: a requester cancels their own pending request with Operate; for others it takes Manage.
- Visibility: a file can be limited to managers (see File Storage).

Keep two things apart: "Roles" are the roles of this service. "Snowflake roles" are privileges inside a Snowflake account. The interface always uses the full term "Snowflake roles", and the routes are /ui/roles and /ui/snowflake-roles.

### Admin screens

All need Admin.

- Users: list with roles, rights, status and last login; create, lock, unlock, delete
- User: name, e-mail, language, roles, new password; shows the resulting rights
- Roles: list with rights and number of users; create, delete
- Role: name, description, rights; the rights of Administrator are read-only
- Rights matrix: roles as rows, rights as columns; a click grants or revokes. Granting a right also grants what it includes, and revoking it also revokes what builds on it. grantScope and revokeScope already do this.
- Audit log: who changed what, sign-ins, refused calls, downloads; filter by category
- Tenants: plan, quotas, suspend, onboard, offboard (provider tenant only)

### Existing safeguards the screens must show

- There is always at least one unlocked administrator.
- Nobody can lock or delete themselves.
- A role needs at least one right.

The use cases enforce these rules. The console shows their message and restores the previous state of the matrix row.

### Backend and data model

- No new entities: Role, UserAccount, IManageRoles and IManageUsers are reused.
- With the built-in login, the console reads the roles on every request. A revoked role or a locked user takes effect on the next click.
- REST and OData use the rights in the token. There a change applies when the token expires (tokenTtlSeconds, default one hour).
- With XSUAA, users and roles are maintained as role collections in SAP BTP. The Users, Roles and Rights matrix entries are then hidden, and their pages show a notice. Audit log and Tenants stay.

## File Storage

### Purpose

Documents that belong to accounts and requests: contracts, approvals, data product descriptions, exports. It is not a place for secrets such as private keys or passwords; the upload form says so.

### Data model

New entity StoredFile, collection snowflake.files, with the usual id, tenant and audit fields plus:

- name, folder (a label, not a path on disk), description
- accountId, requestId: both optional; without them the file belongs to the tenant
- mimeType (from the file extension, not from the browser), sizeBytes, sha256
- scannedAt and scanId: when the file was found clean, and the scan in the malware-scanning service
- visibility: everyone (default) or managers

Also:

- TenantQuota gets storageBytes, and TenantEntry gets maxStorageBytes to override it. Defaults: free 100 MB, standard 10 GB, enterprise unlimited. Append the new field at the end, because the quota values are set by position.
- The tenant input, OData model, metadata.xml copy and Fiori tenant dialog need the new field.

### Storage approach

- Metadata: document store, through the existing generic repository. This provides filtering by account and tenant separation.
- Contents: port IFileStorage with put, read, remove, list and removeTenant.
- Adapters: memory (when storage is memory) and filesystem (all other cases), at fileStorageDir/<tenant>/<id>.bin.
- Paths are built only from validated ids, never from file names. Files are written under a temporary name and then renamed.
- An object store can be added later as a third adapter without touching the use case.

### Upload

1. The form sends the file as multipart/form-data to POST /ui/files. REST: POST /api/v1/snowflake/files with the file as body.
2. The controller checks session and CSRF token (REST: bearer token).
3. The use case checks the right, name, size limit, storage quota, and that the account or request exists.
4. It computes the SHA-256 and has the content scanned (see Malware scan).
5. Only if the result is clean, it stores the content, then saves the metadata.
6. It writes file.uploaded to the audit log.

If step 5 stops halfway, only unreferenced content remains. Housekeeping removes such content once it is an hour old.

### Malware scan

The scan is mandatory and happens during the upload, while the user waits. No unscanned file is ever stored, so no waiting state or quarantine is needed in this service.

The port IMalwareScanner takes file name, content and a reference, and returns a verdict with finding and scan id. The adapter calls the platform's malware-scanning service:

- It gets a token with client credentials: from /auth/token of that service with the built-in login, from XSUAA on SAP BTP. The service account there has the rights Read and Scan. The token is reused until shortly before it expires.
- It sends the content as body to POST /api/v1/malware-scanning/scan, with fileName and reference (tenant and file id) as query parameters.

How the answer is used:

- A file is accepted only if verdict is clean, malwareDetected and encryptedContentDetected are false, and SHA256 equals the own checksum.
- Checking malwareDetected alone is wrong. A file the scanner refuses to inspect, for example because of its size, has the verdict rejected while malwareDetected is false.
- infected, suspicious and rejected: the upload is refused with 422. The message names the finding.
- encrypted: refused with 422 as well, because the content cannot be checked. The message asks for an unencrypted file.
- Service unreachable, timeout, error or incomplete answer: refused with 503 and the request to try again later. There is no exception that stores the file anyway. SnowflakeErrorKind needs a new kind for this, mapped to 503 in REST.
- Refusals are written to the audit log as file.refused, with user, file name, verdict, finding and scan id. Failed scans are written as file.scanFailed.

Limits to know:

- Files are scanned once, at upload. Malware that only later signatures recognize stays undetected in stored files.
- The built-in signatures of the malware-scanning service are the EICAR test file, two harmless test patterns and a few script, macro and file name patterns, plus heuristics. This does not replace an antivirus engine. For production, maintain real signatures there or connect a real engine; the port stays the same.
- Scans of all Snowflake tenants run under one tenant of the scan service and share its daily quota. Its plan must allow files of maxFileBytes: free allows 1 MB, standard 20 MB.
- The scan service records file names, checksums and findings, but does not keep the content.

### Download

1. GET /ui/files/{id}/download, or GET /api/v1/snowflake/files/{id}/content.
2. The use case checks right and visibility, reads the content and writes file.downloaded to the audit log.
3. The answer always has Content-Disposition: attachment, X-Content-Type-Options: nosniff and Cache-Control: no-store. Uploaded HTML or SVG is therefore never displayed under the service's address.

There are no public or signed links; every download needs a signed-in user.

### Access control

- List and download, visibility everyone: Read
- List and download, visibility managers: Manage, or being the uploader
- Upload to an own pending request: Operate
- Upload to an account, another request or the tenant: Manage
- Change description, folder or visibility: Manage
- Delete: Manage; or Operate for an own file while its request is pending
- Admin alone gives no additional access to files
- A file the caller may not see answers "not found", so its existence is not revealed

The use case enforces these rules, so console and REST behave the same.

### Life cycle

- Completing a request also assigns its files to the resulting account.
- Deleting an account deletes the metadata of its files.
- Deleting a request, or its removal by housekeeping, deletes its files unless they belong to an account. In that case only the link to the request is cleared. Housekeeping removes requests directly through the repository, so it needs this rule as well.
- In these cases the contents follow with the housekeeping of unreferenced content.
- Offboarding a tenant removes metadata and contents immediately.

### Frontend

- Files page: folders, search, table and upload form
- During the upload the button is disabled and shows that the file is being scanned
- A Files section on the account and request pages
- Details, checksum and actions in the right sidebar

## Internationalization (English and German)

### Where translations are stored

- Console texts: presentation/web/i18n.d, one table per language, keys such as nav.accounts or files.upload
- Business messages and field names: the existing catalog domain/exceptions/messages.d
- Fiori app: its existing i18n.properties files, unchanged

The tables are compiled in, so there are no files to deploy or lose. Templates never contain text, only page.t("key"). Placeholders are {0}, {1}. A missing German text falls back to English, a missing key shows the key.

A unit test compares both tables: same keys, same placeholders, no empty text. A second test checks that every key used in the templates exists.

### How the language is chosen

The first match wins:

1. the cookie sf_lang
2. the query parameter sap-language, or the browser's Accept-Language
3. defaultLanguage from the configuration

At login, the language of the user profile sets the cookie if there is none.

### Switching

- The header has a language menu on every page, and the login page offers it too.
- GET /ui/lang/{en|de}?back=... sets the cookie and returns to the same page. The return address must start with /ui; anything else leads to the dashboard.
- With the built-in login, the choice is also saved in the user profile.

### What is translated

- Navigation, sidebars, forms, messages, help, status values, the names of rights and of built-in roles
- Dates and numbers: 2026-12-24 and 1,234.5 in English, 24.12.2026 and 1.234,5 in German. page.d does the formatting.
- Not translated: names entered by users, custom roles, Snowflake privileges such as SELECT, audit event names
- The html element carries the current language, and answers carry Content-Language.

## Implementation Notes

### Conflicts between the components, and their resolution

- Approuter and console both use the header X-CSRF-Token. The approuter would reject the console's forms. Add a route ^/ui(/.*)?$ with csrfProtection false and scope Read, before the catch-all route. The console then checks its own token.
- Upload size and request limit: maxRequestBytes is 4 MB for the whole server. Set the server limit to the larger of maxRequestBytes and maxFileBytes plus 1 MB for the form. REST and OData keep their own 4 MB limit, except for the file upload.
- Read-only container: vibe.d writes multipart uploads to temporary files, but the Kubernetes container has a read-only file system. Mount an emptyDir at /tmp.
- Persistent files: in containers set SNOWFLAKE_FILE_STORAGE_DIR=/data/files. The existing volume is 1 GB, so size it for the quotas.
- Cloud Foundry: the local disk is lost on restart, while the metadata in MongoDB would remain. Mount a volume service, or keep file storage disabled there until an object store adapter exists.
- Several instances: they need shared file storage. A ReadWriteOnce volume is not enough.
- Memory: contents are read completely into memory. Kubernetes allows 256 MB, so keep maxFileBytes at 16 MB or raise the limit.
- Timeouts: the approuter waits 60 seconds for an answer. The scan timeout must stay well below that; 30 seconds leaves time to store the file.
- Network: the Snowflake service must reach the malware-scanning service. Kubernetes needs its address in the config map and the secret in snowflake-secret; the MTA needs both in snowflake-config.
- Language and expanding text: German labels are longer. Test both sidebars in German at 992 px.

### New settings

- webConsole: true; turns /ui on or off
- fileStorageEnabled: true; hides the pages and rejects the REST calls when false
- fileStorageDir: data/files
- maxFileBytes: 16777216 (16 MB)
- malwareScanUrl: empty; address of the malware-scanning service
- malwareScanTokenUrl: empty; default is /auth/token of that address
- malwareScanClientId, malwareScanClientSecret: empty; set only through the environment or the snowflake-config service
- malwareScanTimeoutSeconds: 30
- publicDir: public

If file storage is enabled but malwareScanUrl or the credentials are missing, the service starts, logs a warning and treats file storage as disabled. There is deliberately no setting that skips the scan. Tests use a scanner replacement passed to the container.

### Security checklist

- Session cookie: HttpOnly, SameSite=Strict, Secure with HTTPS, path /ui
- CSRF token on every POST, including login and logout
- Pages with X-Frame-Options: DENY and Cache-Control: no-store
- Diet output escaped with = or #{}; never != for user data
- Content-Security-Policy: default-src 'self'; img-src 'self' data:; object-src 'none'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'. This is possible because all files come from the service.
- For this policy, the templates contain no inline scripts, style attributes or onclick/onsubmit handlers. The script that applies the sidebar state is a small file loaded in the page head without defer. In htmx, turn off allowEval and includeIndicatorStyles.
- Scan service: HTTPS outside the cluster; credentials never in default.json or the log

### Order of implementation

Each step leaves the service working.

1. Console base: static files, views, layout, page.d, login, CSRF, approuter route. Both languages from the start, because adding them later means touching every template.
2. Both sidebars, with navigation by rights, notifications and help.
3. Access management screens and the test of all routes with all roles.
4. Snowflake pages.
5. File storage with the malware scan: domain, ports, adapters, use case and REST first, then the pages and the links to accounts and requests.
6. Quotas, housekeeping, offboarding, deployment files.
7. Update README.md, naf.md, uml.md and snowflake.md.

### Acceptance tests

- Every console route with Viewer, DataOperator, AccountManager, Administrator, and without login
- A revoked role takes effect on the next console request
- The last administrator cannot be removed through any screen
- Upload and download return identical bytes (SHA-256) on the memory and filesystem adapters
- Files of another tenant, and restricted files, answer "not found"
- Uploads above the size limit or quota are refused and leave no content behind
- Offboarding leaves no files on disk
- The EICAR test file is refused by the real malware-scanning service, and nothing is stored
- With a replaced scanner: suspicious, encrypted, rejected, a wrong checksum, a timeout and an error all refuse the upload and leave no content behind
- Without scan settings, the service starts and file storage is disabled
- The console works without internet access, and the browser reports no violation of the Content-Security-Policy
- The text tables are complete, and every page renders in English and German
- Sidebar states survive a reload, and both work by keyboard

### Decisions taken

- Tabler, icons and htmx are served by the service, not by a CDN.
- Storage quotas per plan: free 100 MB, standard 10 GB, enterprise unlimited.
- Every upload is scanned for malware; without a clean result it is refused.
