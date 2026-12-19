/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The simulated integration runtime: deployment checks of a flow and the
/// processing of one message (pure functions; the use cases record the
/// results). Processing is deterministic, so demos and tests can provoke
/// failures:
///
///   - a flow without receiver endpoint cannot deliver
///   - a mapping that is not active fails the message
///   - a JSON (XML) source mapping needs a JSON (XML) payload
///   - a payload containing "simulate-error" is refused by the receiver
///     (HTTP 500); one containing "simulate-timeout" times out on the first
///     attempt only (a transient failure: the retry succeeds)
module uim.platform.integration_suite.domain.services.runtime;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// Marker texts of the payload that provoke failures.
enum string errorMarker = "simulate-error";
enum string timeoutMarker = "simulate-timeout";

/// Why a flow cannot be deployed at all (catalog key and arguments; key ""
/// if it can). Mappings that are not active do not block the deployment —
/// it fails at runtime (see deploymentFailure).
string[] deploymentBlocker(const IntegrationFlow f, const IntegrationPackage p) {
  if (p.status == PackageStatus.deprecated_)
    return ["rule.packageDeprecated", p.id.value];
  if (f.receiverEndpoint.length == 0)
    return ["rule.flowNoReceiver", f.id.value];
  if (f.senderEndpoint.length == 0)
    return ["rule.flowNoSender", f.id.value];
  return [""];
}

/// The reason the runtime refuses a deployment ("" = it starts): the
/// referenced mapping is missing or not active.
string deploymentFailure(const IntegrationFlow f, const MessageMapping m) {
  if (f.mappingId.length == 0)
    return "";
  if (m.isNull)
    return "Message mapping '" ~ f.mappingId ~ "' does not exist";
  if (m.status != MappingStatus.active)
    return "Message mapping '" ~ f.mappingId ~ "' is not active (" ~ cast(string) m.status ~ ")";
  return "";
}

/// The result of processing one message.
struct ProcessingOutcome {
  MessageStatus status = MessageStatus.completed;
  long durationMs;
  string error;
}

/// Process a payload with a started flow (m: its mapping or MessageMapping.init).
ProcessingOutcome processMessage(const IntegrationFlow f, const MessageMapping m, string payload, long attempt = 1) @trusted {
  ProcessingOutcome o;
  o.durationMs = 12 + cast(long) f.steps.length * 9 + cast(long)(payload.length / 2048);
  string fail(string reason) {
    o.status = MessageStatus.failed;
    o.error = reason;
    return reason;
  }

  auto lower = payload.toLower;
  if (f.receiverEndpoint.length == 0)
    fail("No receiver endpoint is configured");
  else if (f.mappingId.length && (m.isNull || m.status != MappingStatus.active))
    fail("Message mapping '" ~ f.mappingId ~ "' is not active");
  else if (f.mappingId.length && m.sourceStandard == B2bStandard.json && !looksLikeJson(payload))
    fail("Mapping '" ~ f.mappingId ~ "' expects a JSON payload");
  else if (f.mappingId.length && m.sourceStandard == B2bStandard.xml && !payload.strip.startsWith("<"))
    fail("Mapping '" ~ f.mappingId ~ "' expects an XML payload");
  else if (lower.canFind(timeoutMarker) && attempt <= 1) {
    fail("The receiver did not answer within " ~ f.timeoutSeconds.to!string ~ " s");
    o.durationMs = f.timeoutSeconds * 1000;
  } else if (lower.canFind(errorMarker))
    fail("The receiver returned HTTP 500 (Internal Server Error)");
  return o;
}

/// Does the text parse as JSON?
bool looksLikeJson(string text) @trusted {
  auto t = text.strip;
  if (t.length == 0 || (t[0] != '{' && t[0] != '['))
    return false;
  try {
    parseJsonString(t);
    return true;
  } catch (Exception) {
    return false;
  }
}

///
unittest {
  IntegrationPackage p;
  p.id = IntegrationPackageId("p");
  IntegrationFlow f;
  f.id = IntegrationFlowId("f");
  f.steps = ["Content Modifier", "Request Reply"];
  assert(deploymentBlocker(f, p)[0] == "rule.flowNoReceiver");
  f.receiverEndpoint = "https://erp.example.com/orders";
  f.senderEndpoint = "/orders";
  assert(deploymentBlocker(f, p)[0] == "");
  p.status = PackageStatus.deprecated_;
  assert(deploymentBlocker(f, p)[0] == "rule.packageDeprecated");

  MessageMapping m;
  assert(deploymentFailure(f, m) == "");
  f.mappingId = "map";
  assert(deploymentFailure(f, m).canFind("does not exist"));
  m.id = MessageMappingId("map");
  m.sourceStandard = B2bStandard.json;
  assert(deploymentFailure(f, m).canFind("not active"));
  m.status = MappingStatus.active;
  assert(deploymentFailure(f, m) == "");

  assert(processMessage(f, m, `{"order": 1}`).status == MessageStatus.completed);
  assert(processMessage(f, m, "<order/>").error.canFind("JSON"));
  assert(processMessage(f, m, `{"note": "simulate-error"}`).status == MessageStatus.failed);
  auto t = processMessage(f, m, `{"note": "SIMULATE-TIMEOUT"}`);
  assert(t.status == MessageStatus.failed && t.durationMs == 60_000);
  assert(processMessage(f, m, `{"note": "simulate-timeout"}`, 2).status == MessageStatus.completed);
  assert(looksLikeJson("[1,2]") && !looksLikeJson("{oops"));
}
