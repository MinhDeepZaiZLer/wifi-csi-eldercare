"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {
  createToolHandlers,
  tools,
} = require("./server");

const chainId = "1d439d70-9f95-11f1-8629-5f142b6ab524";

function createClientStub() {
  const calls = [];
  return {
    calls,
    request: async (...args) => {
      calls.push(args);
      return { ok: true };
    },
  };
}

test("registers read and explicitly gated write tools", () => {
  assert.deepEqual(
    tools.map((tool) => tool.name),
    [
      "list_rule_chains",
      "get_rule_chain",
      "get_rule_chain_metadata",
      "save_rule_chain",
      "save_rule_chain_metadata",
      "delete_rule_chain",
    ],
  );
});

test("lists Rule Chains with bounded pagination", async () => {
  const client = createClientStub();
  const handlers = createToolHandlers(client);
  await handlers.list_rule_chains({ page: 1, pageSize: 50 });
  assert.deepEqual(client.calls[0], [
    "GET",
    "/api/ruleChains?page=1&pageSize=50",
  ]);
  await assert.rejects(
    handlers.list_rule_chains({ pageSize: 101 }),
    /pageSize must be an integer between 1 and 100/,
  );
});

test("reads only a UUID-addressed Rule Chain", async () => {
  const client = createClientStub();
  const handlers = createToolHandlers(client);
  await handlers.get_rule_chain({ ruleChainId: chainId });
  assert.deepEqual(client.calls[0], [
    "GET",
    `/api/ruleChain/${chainId}`,
  ]);
  await assert.rejects(
    handlers.get_rule_chain({ ruleChainId: "not-an-id" }),
    /must be a valid UUID/,
  );
});

test("reads the Rule Chain metadata endpoint for nodes and connections", async () => {
  const client = createClientStub();
  const handlers = createToolHandlers(client);
  await handlers.get_rule_chain_metadata({ ruleChainId: chainId });
  assert.deepEqual(client.calls[0], [
    "GET",
    `/api/ruleChain/${chainId}/metadata`,
  ]);
});

test("requires explicit confirmation before saving or deleting", async () => {
  const client = createClientStub();
  const handlers = createToolHandlers(client);
  const ruleChain = { name: "Test chain" };

  await assert.rejects(
    handlers.save_rule_chain({ ruleChain, confirm: false }),
    /confirm=true/,
  );
  await handlers.save_rule_chain({ ruleChain, confirm: true });
  assert.deepEqual(client.calls[0], ["POST", "/api/ruleChain", ruleChain]);

  await assert.rejects(
    handlers.save_rule_chain_metadata({
      ruleChainId: chainId,
      metadata: {},
      confirm: false,
    }),
    /confirm=true/,
  );
  await handlers.save_rule_chain_metadata({
    ruleChainId: chainId,
    metadata: { nodes: [], connections: [] },
    confirm: true,
  });
  assert.deepEqual(client.calls[1], [
    "POST",
    "/api/ruleChain/metadata",
    {
      nodes: [],
      connections: [],
      ruleChainId: { entityType: "RULE_CHAIN", id: chainId },
    },
  ]);

  await assert.rejects(
    handlers.delete_rule_chain({
      ruleChainId: chainId,
      confirmation: "yes",
    }),
    /Deletion blocked/,
  );
  await handlers.delete_rule_chain({
    ruleChainId: chainId,
    confirmation: `DELETE:${chainId}`,
  });
  assert.deepEqual(client.calls[2], ["DELETE", `/api/ruleChain/${chainId}`]);
});
