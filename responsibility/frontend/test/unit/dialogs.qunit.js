/* global QUnit */
sap.ui.define(["uim/responsibility/model/dialogs", "uim/responsibility/model/models"], function (dialogs, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("payloads", function (assert) {
    var rule = Object.assign(models.emptyForms().rule, { id: "po-large", contextId: "po", name: "Large orders",
      ruleType: "businessRule", teamId: "cfo", expression: "amount > 100000", roles: "responsible, accountable",
      agents: "ada@example.com\nbob@example.com", priority: "10" });
    var created = dialogs.rule.payload(rule);
    assert.deepEqual(created.roles, ["responsible", "accountable"]);
    assert.deepEqual(created.agents, ["ada@example.com", "bob@example.com"]);
    assert.strictEqual(created.priority, 10);
    assert.notOk("functionIds" in created, "empty lists are left to the backend");
    assert.notOk("edit" in created);
    var edited = dialogs.rule.payload(Object.assign({}, rule, { edit: true, functionIds: "" }));
    assert.notOk("id" in edited, "the key is not patched");
    assert.notOk("contextId" in edited, "immutable members are not patched");
    assert.deepEqual(edited.functionIds, [], "an empty list clears on PATCH");
    var team = dialogs.team.payload(Object.assign(models.emptyForms().team, { id: "t", name: "T", teamTypeId: "x",
      edit: true }));
    assert.notOk("status" in team, "the team status changes via SetTeamStatus only");
    var member = dialogs.member.payload(Object.assign(models.emptyForms().member, { teamId: "t", userId: "ada" }));
    assert.deepEqual(member, { teamId: "t", userId: "ada", role: "responsible" });
  });
});
