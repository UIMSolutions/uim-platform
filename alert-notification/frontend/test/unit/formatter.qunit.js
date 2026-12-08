/* global QUnit */
sap.ui.define(["uim/alertnotification/model/formatter"], function (formatter) {
  "use strict";

  QUnit.module("formatter");

  QUnit.test("states and icons", function (assert) {
    assert.strictEqual(formatter.state("active"), "Success");
    assert.strictEqual(formatter.state("failed"), "Error");
    assert.strictEqual(formatter.state("provisioning"), "Information");
    assert.strictEqual(formatter.state("deny"), "Error");
    assert.strictEqual(formatter.state("nonsense"), "None");
    assert.strictEqual(formatter.icon("stopped"), "sap-icon://stop");
    assert.strictEqual(formatter.icon("zset"), "sap-icon://sort");
  });

  QUnit.test("sizes, times and texts", function (assert) {
    assert.strictEqual(formatter.enumText("allkeys-lru"), "allkeys-lru", "without component: the value");
    assert.strictEqual(formatter.memory(512), "512 MB");
    assert.strictEqual(formatter.memory(2048), "2 GB");
    assert.strictEqual(formatter.memory("1,536"), "1.5 GB", "formatted texts of typed V4 bindings");
    assert.strictEqual(formatter.kilobytes(1), "1 KB");
    assert.strictEqual(formatter.kilobytes(3145728), "3 GB");
    assert.strictEqual(formatter.bytes(124), "124 B");
    assert.strictEqual(formatter.memoryUsage(1, 2048), "1 KB / 2 GB");
    assert.strictEqual(formatter.memoryUsage(null, null), "");
    assert.strictEqual(formatter.percentText("80"), "80 %");
    assert.strictEqual(formatter.usageState(95), "Error");
    assert.strictEqual(formatter.usageState(10), "Good");
    assert.strictEqual(formatter.ttl(-1), "∞", "persistent keys");
    assert.strictEqual(formatter.ttl(null), "∞");
    assert.strictEqual(formatter.ttl(42), "42 s");
    assert.strictEqual(formatter.ttl(1800), "30 min");
    assert.strictEqual(formatter.ttl(7500), "2 h 5 min");
    assert.strictEqual(formatter.ttl(259200), "3 d");
    assert.strictEqual(formatter.endpoint("cache.eu10.redis.aws.example", 6380), "cache.eu10.redis.aws.example:6380");
    assert.strictEqual(formatter.location("eu10", "aws"), "eu10 (AWS)");
    assert.deepEqual(formatter.splitList("aws, gcp;azure"), ["aws", "gcp", "azure"]);
    assert.strictEqual(formatter.join(["a", "b"]), "a, b");
    assert.strictEqual(formatter.prettyJson("{\"a\":1}"), "{\n  \"a\": 1\n}");
    assert.strictEqual(formatter.shortValue(new Array(100).join("x")).length, 80);
  });

  QUnit.test("KPI colours", function (assert) {
    assert.strictEqual(formatter.kpiColor("failedInstances", 1), "Error");
    assert.strictEqual(formatter.kpiColor("failedInstances", 0), "Neutral");
    assert.strictEqual(formatter.kpiColor("activeInstances", 2), "Good");
    assert.strictEqual(formatter.kpiColor("expiringBindings", 1), "Critical");
    assert.strictEqual(formatter.kpiColor("hitRatePercent", 80), "Good");
    assert.strictEqual(formatter.kpiColor("hitRatePercent", 30), "Error");
    assert.strictEqual(formatter.kpiColor("cacheEntries", 9), "Neutral");
  });
});
