/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant, created through the driving ports so
/// every business rule applies: a German and an American broker with a
/// bridge, order and invoice queues with a dead message queue, topics with
/// schemas, applications, subscriptions and messages in several states.
module uim.platform.event_mesh.application.services.demo_data;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

enum string demoOrderSchema = `{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "OrderCreated",
  "type": "object",
  "required": ["orderId", "customer", "amount"],
  "properties": {
    "orderId": { "type": "string" },
    "customer": { "type": "string" },
    "amount": { "type": "number" },
    "currency": { "type": "string" }
  }
}`;

enum string demoInvoiceSchema = `{
  "type": "record",
  "name": "InvoicePosted",
  "namespace": "uim.demo",
  "fields": [
    { "name": "invoiceId", "type": "string" },
    { "name": "orderId", "type": "string" },
    { "name": "total", "type": "double" }
  ]
}`;

SeedResult seedDemoData(EventMeshPorts ports, TenantId t, UserId actor) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.brokers.list(t, system).length > 0)
    throw EventMeshException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;
  auto operator = Caller.system("olivia.operator");

  // brokers
  void broker(string id, string name, string description, string region, BrokerServiceStatus status, string host) {
    BrokerServiceInput i;
    i.name = name;
    i.description = description;
    i.status = status;
    i.region = region;
    i.version_ = "10.8.1";
    i.msgVpnName = id;
    i.maxQueueDepth = 10_000;
    i.smfUri = "tcps://" ~ host ~ ":55443";
    i.mqttUri = "ssl://" ~ host ~ ":8883";
    i.amqpUri = "amqps://" ~ host ~ ":5671";
    i.restUri = "https://" ~ host ~ ":9443";
    ports.brokers.create(createCommand(t, operator, id, i));
    r.brokers++;
  }

  broker("eu-prod", "EU production", "Orders and invoices of the European shops", "eu10", BrokerServiceStatus.running,
    "eu-prod.example.com");
  broker("us-prod", "US production", "Orders of the American shops", "us10", BrokerServiceStatus.running,
    "us-prod.example.com");
  broker("dev", "Development", "Sandbox of the developers", "eu10", BrokerServiceStatus.stopped, "dev.example.com");

  // schemas (drafts are activated by an update, as people would do)
  void schema(string id, string name, SchemaFormat format, string content, string description) {
    SchemaInput i;
    i.name = name;
    i.description = description;
    i.format = format;
    i.schemaContent = content;
    ports.schemas.create(createCommand(t, operator, id, i));
    SchemaInput change;
    change.status = "active";
    ports.schemas.update(updateCommand(t, operator, id, change, "status"));
  }

  schema("order-created-v1", "OrderCreated", SchemaFormat.json, demoOrderSchema, "A customer placed an order");
  schema("invoice-posted-v1", "InvoicePosted", SchemaFormat.avro, demoInvoiceSchema, "An invoice was posted");

  // queues
  void queue(string id, string brokerId, string name, string description, string deadQueue = "", long redeliveries = 3) {
    QueueInput i;
    i.brokerServiceId = brokerId;
    i.name = name;
    i.description = description;
    i.deadMessageQueue = deadQueue;
    i.maxRedeliveryCount = redeliveries;
    ports.queues.create(createCommand(t, operator, id, i));
    r.queues++;
  }

  queue("eu-dead", "eu-prod", "dead.messages", "Messages nobody could process");
  queue("eu-billing", "eu-prod", "billing.orders", "Orders waiting for their invoice", "eu-dead", 1);
  queue("eu-shipping", "eu-prod", "shipping.orders", "Orders waiting for their shipment", "eu-dead");
  queue("us-analytics", "us-prod", "analytics.orders", "All orders, for the reporting");

  // topics
  void topic(string id, string brokerId, string name, string topicString, string schemaId) {
    TopicInput i;
    i.brokerServiceId = brokerId;
    i.name = name;
    i.topicString = topicString;
    i.schemaId = schemaId;
    ports.topics.create(createCommand(t, operator, id, i));
    r.topics++;
  }

  topic("eu-order-created", "eu-prod", "Order created", "orders/eu/created", "order-created-v1");
  topic("eu-invoice-posted", "eu-prod", "Invoice posted", "invoices/eu/posted", "invoice-posted-v1");
  topic("us-order-created", "us-prod", "Order created", "orders/us/created", "order-created-v1");

  // applications
  void application(string id, string brokerId, string name, EventApplicationType type, ProtocolType protocol,
    string[] publishes, string[] subscribes) {
    ApplicationInput i;
    i.brokerServiceId = brokerId;
    i.name = name;
    i.status = "active";
    i.applicationType = type;
    i.protocol = protocol;
    i.clientUsername = id;
    i.publishTopics = publishes;
    i.subscribeTopics = subscribes;
    ports.applications.create(createCommand(t, operator, id, i));
  }

  application("web-shop", "eu-prod", "Web shop", EventApplicationType.publisher, ProtocolType.rest, ["orders/>"], null);
  application("billing", "eu-prod", "Billing", EventApplicationType.both, ProtocolType.amqp, ["invoices/>"], ["orders/>"]);
  application("analytics", "us-prod", "Analytics", EventApplicationType.subscriber, ProtocolType.smf, null, ["orders/>"]);

  // subscriptions
  void subscription(string id, string brokerId, string name, string filter, string queueId, string applicationId = "",
    string selector = "") {
    SubscriptionInput i;
    i.brokerServiceId = brokerId;
    i.name = name;
    i.topicFilter = filter;
    i.queueId = queueId;
    i.applicationId = applicationId;
    i.selector = selector;
    ports.subscriptions.create(createCommand(t, operator, id, i));
    r.subscriptions++;
  }

  subscription("eu-orders-billing", "eu-prod", "Orders for billing", "orders/*/created", "eu-billing", "billing");
  subscription("eu-orders-shipping", "eu-prod", "Orders for shipping", "orders/>", "eu-shipping");
  subscription("eu-urgent-orders", "eu-prod", "Urgent orders", "orders/>", "", "", "priority = 'urgent'");
  subscription("us-orders-analytics", "us-prod", "Orders for analytics", "orders/>", "us-analytics", "analytics");

  // the bridge carries the European orders to the American reporting
  BridgeInput b;
  b.name = "EU orders to US";
  b.description = "The reporting runs in the United States";
  b.sourceServiceId = "eu-prod";
  b.targetServiceId = "us-prod";
  b.status = "active";
  b.remoteAddress = "tcps://us-prod.example.com:55443";
  b.topicSubscriptions = ["orders/eu/>"];
  ports.bridges.create(createCommand(t, operator, "eu-us", b));

  // messages
  void publish(string brokerId, string topicString, string payload, string priority = "normal", string publisher = "") {
    PublishRequest p;
    p.tenantId = t;
    p.caller = operator;
    p.brokerServiceId = brokerId;
    p.topicString = topicString;
    p.payload = payload;
    p.priority = priority;
    p.publisherId = publisher;
    p.correlationId = "demo-" ~ (r.messages + 1).to!string;
    ports.messages.publish(p);
    r.messages++;
  }

  publish("eu-prod", "orders/eu/created", `{"orderId":"4711","customer":"Bike Shop Berlin","amount":1299.5,"currency":"EUR"}`,
    "normal", "web-shop");
  publish("eu-prod", "orders/eu/created", `{"orderId":"4712","customer":"Radhaus Hamburg","amount":89,"currency":"EUR"}`,
    "normal", "web-shop");
  publish("eu-prod", "orders/eu/created", `{"orderId":"4713","customer":"Cycles Paris","amount":2450,"currency":"EUR"}`,
    "urgent", "web-shop");
  publish("us-prod", "orders/us/created", `{"orderId":"9001","customer":"Boston Bikes","amount":560,"currency":"USD"}`);
  publish("eu-prod", "invoices/eu/posted", `{"invoiceId":"F-1","orderId":"4711","total":1299.5}`, "normal", "billing");

  // billing processed the first message, refused the second one for good
  ReceiveRequest q;
  q.tenantId = t;
  q.caller = operator;
  q.queueId = "eu-billing";
  ports.messages.acknowledge(t, ports.messages.receive(q).id, operator);
  foreach (_; 0 .. 2)
    ports.messages.reject(t, ports.messages.receive(q).id, operator);
  return r;
}
