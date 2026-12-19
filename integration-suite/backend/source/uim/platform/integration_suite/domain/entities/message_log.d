/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A message processing log of the integration runtime (message
/// monitoring): one message that a started flow processed — when, from which
/// sender to which receiver, how long it took and how it ended. Failed
/// messages can be retried (a new log, the old one becomes "retried") or
/// cancelled. The payload is kept only while a message is failed (for the
/// retry) and dropped once it is retried or cancelled.
module uim.platform.integration_suite.domain.entities.message_log;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct MessageLog {
  mixin TenantEntity!MessageLogId;

  string flowId;
  string flowVersion;
  MessageStatus status = MessageStatus.completed;
  string sender;
  string receiver;
  string correlationId; /// business correlation (e.g. the order number)
  long sizeBytes;
  long durationMs;
  string error; /// why the receiver refused the message
  string payload; /// only while failed (retry)
  string retryOf; /// the failed message this one retries
  string retriedBy; /// the retry of this message
  long attempt = 1;
  string channel = "ui"; /// ui, api, event, retry, demo
  long processedAt; /// std time

  void validate() const {
    requireId(id.value, "messageId");
    requireId(flowId, "flowId");
    requireMaxLength(correlationId, 200, "correlationId");
    requireMaxLength(error, 2000, "error");
  }
}

///
unittest {
  MessageLog m;
  m.id = MessageLogId("m1");
  m.flowId = "replicate-orders";
  m.validate();
  m.flowId = "";
  assert(failsWith(IsuErrorKind.invalid, () { m.validate(); }));
}
