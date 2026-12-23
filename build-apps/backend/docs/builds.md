# Checks and builds

A build runs in three steps: check the application, bundle its definition, keep the result. It takes milliseconds, so the request that starts it returns the finished build.

## Check

`POST /api/v1/build-apps/applications/{id}/build` runs the same check as `GET /api/v1/build-apps/applications/{id}/check`. Errors stop the build. Warnings are recorded with it.

| Code | Severity | Meaning |
|---|---|---|
| noPages | error | the application has no pages |
| noStartPage | error | no page is the start page |
| unknownComponent | error | a page uses a component that is not in the palette |
| entityWithoutFields | error | a data entity has no fields |
| connectionIncomplete | error | address, destination or credentials are missing |
| unknownReference | error | a logic flow refers to an entity or connection that does not exist |
| noIcon | warning | a mobile application has no icon |
| emptyPage | warning | a page has no components |
| deprecatedComponent | warning | a page uses a deprecated component |
| entityWithoutKey | warning | a data entity has no primary key |
| connectionDown | warning | a connection is marked as disconnected or in error |
| emptyFlow | warning | an active logic flow has no nodes |

Findings are stored as code and arguments. The text is made in the language of the reader.

## Targets

| Type of the application | Targets |
|---|---|
| web | web |
| mobile | ios, android |
| webAndMobile | web, ios, android, webAndMobile |

## Component tree of a page

A list of components. `component` is the ID in the palette, `props` and `children` are optional.

```json
[
  { "component": "container", "children": [
    { "component": "text", "props": { "text": "My orders", "level": "title" } },
    { "component": "list", "props": { "entity": "order" }, "children": [ { "component": "card" } ] }
  ] }
]
```

## Bundle

`GET /api/v1/build-apps/app-builds/{id}/artifact` returns the bundle of a successful build. A runtime reads it to show the application. The format is `uim.buildapps/1`:

| Member | Content |
|---|---|
| format, target, version, builtAt | the build |
| application | id, name, type, icon, languages, theme, variables, buildConfig |
| pages | route, start, layout, components, styles, variables |
| components | the palette entries the pages use |
| entities | fields, primaryKey, indexes, validation, defaults, relations |
| connections | type, authentication, destination or url, path, headers, query, mapping |
| flows | the active logic flows: trigger, page, nodes, connections, variables, errorHandler |

Credentials are never part of a bundle: the runtime has to obtain its own. A build does not compile native iOS or Android packages.

## Release

Deploying marks a build as the released one of its target, withdraws the previous one of that target and publishes the application. The address (`deployUrl`) is information for the readers: the service copies nothing to it. Deployed builds cannot be deleted; housekeeping removes the others after `buildRetentionDays`.
