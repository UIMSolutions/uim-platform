# Approuter

Single entry point on SAP BTP / Cloud Foundry: XSUAA login, CSRF protection and
routing of `/odata/v4/kyma/*` and `/api/v1/*` to the D backend (destination
`kyma-srv`). The Fiori app is served from `resources/`, which the MTA build fills
with a copy of `../frontend`.

Scopes: `KymaViewer` (read), `KymaDeveloper` (workloads), `KymaAdmin` (runtimes, modules, applications),
`KymaTenantAdmin` (tenants, provider subaccount only) and `Callback` (SaaS registry only).
The approuter enforces read vs. write per route; the backend verifies the token and checks each action.

Multi tenancy: `TENANT_HOST_PATTERN` (set in `mta.yaml`) takes the subscriber from the host name
`<subdomain>-uim-kyma.<domain>`. Every subscriber needs a route to the approuter.

Local run (backend on :8095):

```sh
cf create-service-key kyma-xsuaa local && cf service-key kyma-xsuaa local
# copy the credentials into default-env.json (never commit it — it is in .gitignore)
npm install
npm run start:local   # http://localhost:5000
```
