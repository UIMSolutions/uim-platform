/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The built-in content (LoadBuiltInCatalog, demo content): catalogs with
/// ready-made commands in the style of the SAP Automation Pilot catalogs.
/// Built-in content can be run and copied, not changed. Ids are stable:
/// loading it twice adds nothing.
module uim.platform.automation_pilot.application.services.catalog;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

struct BuiltInCommand {
  string id;
  CommandInput input;
}

struct BuiltInCatalog {
  string id;
  CatalogInput input;
  BuiltInCommand[] commands; /// in dependency order (called commands first)
}

BuiltInCatalog[] builtInCatalogs() {
  BuiltInCommand cmd(string id, string name, string description, string parameters, string steps, string outputs,
    long timeoutSeconds = 600, string[] labels = null) {
    return BuiltInCommand(id, CommandInput("", name, description, "1.0.0", parameters, steps, outputs, timeoutSeconds,
        labels, false));
  }

  enum cfApi = "https://api.cf.$(.execution.input.region).hana.ondemand.com/v3/apps/$(.execution.input.app)";
  enum cfParams = `{"key":"region","default":"eu10","description":"Cloud Foundry region"},`
    ~ `{"key":"app","required":true,"description":"Application GUID"},`
    ~ `{"key":"token","type":"secret","required":true,"description":"OAuth token of the Cloud Foundry API"}`;
  enum auth = `"header.Authorization":"Bearer $(.execution.input.token)"`;

  return [
    BuiltInCatalog("sap-utilities", CatalogInput("Utilities", "General purpose commands: checks, notifications, approvals",
        "1.0.0", ["built-in"]), [
        cmd("echo", "Echo", "Returns the given text (to try the expression language)",
          `[{"key":"text","required":true}]`,
          `[{"name":"echo","kind":"echo","config":{"text":"$(.execution.input.text)"}}]`,
          `[{"key":"text","value":"$(.steps.echo.output.text)"}]`, 60, ["test"]),
        cmd("health-check", "HTTP health check", "Calls a URL and fails unless it answers with the expected status",
          `[{"key":"url","required":true,"description":"URL of the health endpoint"},`
          ~ `{"key":"expectedStatus","default":"200","description":"Expected HTTP status (comma separated)"}]`,
          `[{"name":"probe","kind":"http","retries":2,"config":{"method":"GET","url":"$(.execution.input.url)",`
          ~ `"expectedStatus":"$(.execution.input.expectedStatus)"}}]`,
          `[{"key":"status","value":"$(.steps.probe.output.status)"}]`, 120, ["monitoring"]),
        cmd("send-notification", "Send notification", "Posts a message to a webhook (e.g. a chat channel)",
          `[{"key":"webhook","required":true},{"key":"message","required":true},`
          ~ `{"key":"severity","default":"INFO"}]`,
          `[{"name":"post","kind":"http","retries":1,"config":{"method":"POST","url":"$(.execution.input.webhook)",`
          ~ `"header.Content-Type":"application/json",`
          ~ `"body":"{\"text\":\"[$(.execution.input.severity)] $(.execution.input.message)\"}"}}]`,
          `[{"key":"status","value":"$(.steps.post.output.status)"}]`, 120, ["notification"]),
        cmd("request-approval", "Request approval", "Waits until someone else approves (four eyes)",
          `[{"key":"subject","required":true}]`,
          `[{"name":"approve","kind":"approval","config":{"message":"Approve: $(.execution.input.subject)"}}]`,
          `[{"key":"approvedBy","value":"$(.steps.approve.output.decidedBy)"}]`, 86_400, ["approval"])
      ]),
    BuiltInCatalog("sap-cf-operations", CatalogInput("Cloud Foundry Operations",
        "Operate applications on SAP BTP, Cloud Foundry environment", "1.0.0", ["built-in", "cloud-foundry"]), [
        cmd("cf-restart-app", "Restart application", "Stops and starts a Cloud Foundry application",
          "[" ~ cfParams ~ "]",
          `[{"name":"stop","kind":"http","config":{"method":"POST","url":"` ~ cfApi ~ `/actions/stop",` ~ auth ~ `}},`
          ~ `{"name":"start","kind":"http","retries":1,"config":{"method":"POST","url":"` ~ cfApi ~ `/actions/start",`
          ~ auth ~ `}}]`,
          `[{"key":"status","value":"$(.steps.start.output.status)"}]`, 600, ["cloud-foundry", "remediation"]),
        cmd("cf-scale-app", "Scale application",
          "Scales the web process of an application; more than 10 instances need an approval",
          "[" ~ cfParams ~ `,{"key":"instances","type":"number","required":true}]`,
          `[{"name":"small","kind":"condition","config":{"expression":"$(.execution.input.instances) <= 10",`
          ~ `"otherwise":"stop"}},`
          ~ `{"name":"scale","kind":"http","config":{"method":"POST","url":"` ~ cfApi ~ `/processes/web/actions/scale",`
          ~ auth ~ `,"body":"{\"instances\":$(.execution.input.instances)}"}}]`,
          `[{"key":"scaled","value":"$(.steps.small.output.result)"}]`, 600, ["cloud-foundry"]),
        cmd("cf-scale-app-approved", "Scale application (with approval)",
          "Scales the web process after the approval of someone else",
          "[" ~ cfParams ~ `,{"key":"instances","type":"number","required":true}]`,
          `[{"name":"approve","kind":"approval","config":{"message":"Scale $(.execution.input.app) to `
          ~ `$(.execution.input.instances) instances?"}},`
          ~ `{"name":"scale","kind":"http","config":{"method":"POST","url":"` ~ cfApi ~ `/processes/web/actions/scale",`
          ~ auth ~ `,"body":"{\"instances\":$(.execution.input.instances)}"}}]`,
          `[{"key":"approvedBy","value":"$(.steps.approve.output.decidedBy)"}]`, 86_400, ["cloud-foundry", "approval"]),
        cmd("cf-check-and-restart", "Check and restart application",
          "Restarts the application if its health check fails",
          "[" ~ cfParams ~ `,{"key":"healthUrl","required":true}]`,
          `[{"name":"check","kind":"command","onError":"continue","config":{"command":"health-check",`
          ~ `"input.url":"$(.execution.input.healthUrl)"}},`
          ~ `{"name":"unhealthy","kind":"condition","config":{"expression":"$(.steps.check.status) == failed",`
          ~ `"otherwise":"stop"}},`
          ~ `{"name":"restart","kind":"command","config":{"command":"cf-restart-app",`
          ~ `"input.region":"$(.execution.input.region)","input.app":"$(.execution.input.app)",`
          ~ `"input.token":"$(.execution.input.token)"}}]`,
          `[{"key":"restarted","value":"$(.steps.unhealthy.output.result)"}]`, 900, ["cloud-foundry", "remediation"])
      ])
  ];
}

///
unittest {
  auto catalogs = builtInCatalogs();
  assert(catalogs.length == 2 && catalogs[1].commands.length == 4);
  string[] known;
  foreach (c; catalogs) {
    Catalog x;
    x.id = CatalogId(c.id);
    x.name = c.input.name;
    x.version_ = c.input.version_;
    x.validate();
    foreach (entry; c.commands) {
      Command cmd;
      cmd.id = CommandId(entry.id);
      cmd.catalogId = c.id;
      cmd.name = entry.input.name;
      cmd.parameters = entry.input.parameters;
      cmd.steps = entry.input.steps;
      cmd.outputs = entry.input.outputs;
      cmd.timeoutSeconds = entry.input.timeoutSeconds;
      cmd.normalize();
      cmd.validate();
      foreach (called; cmd.definition.calledCommands)
        assert(known.canFind(called), entry.id ~ " calls " ~ called ~ " before it is defined");
      known ~= entry.id;
    }
  }
}
