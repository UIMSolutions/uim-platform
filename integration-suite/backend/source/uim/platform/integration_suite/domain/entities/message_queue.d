/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A queue of the event mesh: keeps the events of its topic subscriptions
/// until consumers take them. A full queue moves further events to its dead
/// message queue (if set) or discards them. Suspended queues take no events.
module uim.platform.integration_suite.domain.entities.message_queue;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct MessageQueue {
  mixin TenantEntity!MessageQueueId;

  string name;
  string description;
  QueueStatus status = QueueStatus.active;
  long maxMessages = 10_000; /// capacity
  long maxMessageSizeKb = 1024;
  long retentionHours = 168; /// events older than this are discarded
  string deadMessageQueueId; /// optional: receives events when this queue is full
  // runtime (computed)
  long messageCount; /// events waiting
  long enqueuedTotal;
  long discardedTotal;
  long lastEnqueuedAt; /// std time

  bool isFull() const {
    return messageCount >= maxMessages;
  }

  /// Fill level in percent.
  long fillPercent() const {
    return maxMessages > 0 ? min(100, messageCount * 100 / maxMessages) : 0;
  }

  void validate() const {
    requireId(id.value, "queueId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    requireMaxLength(description, 2000, "description");
    requireRange(maxMessages, 1, 10_000_000, "maxMessages");
    requireRange(maxMessageSizeKb, 1, 30_720, "maxMessageSizeKb");
    requireRange(retentionHours, 1, 24 * 365, "retentionHours");
    requireOptionalId(deadMessageQueueId, "deadMessageQueueId");
    if (deadMessageQueueId == id.value)
      throw IsuException.ruleViolation("rule.deadMessageQueueSelf", id.value);
  }
}

///
unittest {
  MessageQueue q;
  q.id = MessageQueueId("orders");
  q.name = "orders";
  q.maxMessages = 4;
  q.messageCount = 3;
  q.validate();
  assert(!q.isFull && q.fillPercent == 75);
  q.messageCount = 4;
  assert(q.isFull);
  q.deadMessageQueueId = "orders";
  assert(failsWith(IsuErrorKind.ruleViolation, () { q.validate(); }));
}
