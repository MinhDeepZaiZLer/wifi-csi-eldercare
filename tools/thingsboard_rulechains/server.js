"use strict";

const fs = require("node:fs");
const path = require("node:path");

const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function readCredentials(env = process.env) {
  const configPath =
    env.THINGSBOARD_MCP_CONFIG ||
    path.join(env.USERPROFILE || "", ".copilot", "mcp-config.json");
  let config;
  try {
    config = JSON.parse(fs.readFileSync(configPath, "utf8"));
  } catch (error) {
    throw new Error(
      `Cannot read ThingsBoard MCP config at ${configPath}: ${error.message}`,
    );
  }

  const server = config?.mcpServers?.thingsboard;
  const apiKey = server?.env?.THINGSBOARD_API_KEY;
  const baseUrl = env.THINGSBOARD_URL || server?.env?.THINGSBOARD_URL;
  if (typeof apiKey !== "string" || !apiKey.trim()) {
    throw new Error("THINGSBOARD_API_KEY is missing from the ThingsBoard MCP config.");
  }
  if (typeof baseUrl !== "string" || !baseUrl.trim()) {
    throw new Error("THINGSBOARD_URL is missing from the ThingsBoard MCP config.");
  }

  let url;
  try {
    url = new URL(baseUrl);
  } catch {
    throw new Error("THINGSBOARD_URL must be a valid HTTP(S) URL.");
  }
  if (!["http:", "https:"].includes(url.protocol)) {
    throw new Error("THINGSBOARD_URL must use HTTP or HTTPS.");
  }

  return { baseUrl: url.origin, apiKey };
}

function assertUuid(value, label) {
  if (typeof value !== "string" || !UUID_PATTERN.test(value)) {
    throw new Error(`${label} must be a valid UUID.`);
  }
}

function createThingsBoardClient({ baseUrl, apiKey, fetchImpl = fetch }) {
  async function request(method, endpoint, body) {
    const response = await fetchImpl(new URL(endpoint, `${baseUrl}/`), {
      method,
      headers: {
        Accept: "application/json",
        "X-Authorization": `ApiKey ${apiKey}`,
        ...(body === undefined ? {} : { "Content-Type": "application/json" }),
      },
      ...(body === undefined ? {} : { body: JSON.stringify(body) }),
      signal: AbortSignal.timeout(20000),
    });

    const responseText = await response.text();
    if (!response.ok) {
      throw new Error(
        `ThingsBoard returned HTTP ${response.status}: ${responseText.slice(0, 1000)}`,
      );
    }
    return responseText ? JSON.parse(responseText) : null;
  }

  return { request };
}

const tools = [
  {
    name: "list_rule_chains",
    description:
      "List tenant Rule Chains. Read-only; returns a paginated list with names and IDs.",
    inputSchema: {
      type: "object",
      properties: {
        page: { type: "integer", minimum: 0, default: 0 },
        pageSize: { type: "integer", minimum: 1, maximum: 100, default: 20 },
      },
      additionalProperties: false,
    },
  },
  {
    name: "get_rule_chain",
    description:
      "Read a Rule Chain entity by UUID, including its name, type, and first node ID.",
    inputSchema: {
      type: "object",
      properties: {
        ruleChainId: { type: "string", format: "uuid" },
      },
      required: ["ruleChainId"],
      additionalProperties: false,
    },
  },
  {
    name: "get_rule_chain_metadata",
    description:
      "Read a Rule Chain's nodes, connections, and first-node metadata by UUID.",
    inputSchema: {
      type: "object",
      properties: {
        ruleChainId: { type: "string", format: "uuid" },
      },
      required: ["ruleChainId"],
      additionalProperties: false,
    },
  },
  {
    name: "save_rule_chain",
    description:
      "Create or update a Rule Chain. This changes live ThingsBoard behavior. Set confirm to true only when the user explicitly requested this exact change. Pass the full Rule Chain JSON object.",
    inputSchema: {
      type: "object",
      properties: {
        ruleChain: { type: "object" },
        confirm: { type: "boolean" },
      },
      required: ["ruleChain", "confirm"],
      additionalProperties: false,
    },
  },
  {
    name: "save_rule_chain_metadata",
    description:
      "Create or update a Rule Chain's nodes and connections. This changes live ThingsBoard behavior. Set confirm to true only when the user explicitly requested this exact change.",
    inputSchema: {
      type: "object",
      properties: {
        ruleChainId: { type: "string", format: "uuid" },
        metadata: { type: "object" },
        confirm: { type: "boolean" },
      },
      required: ["ruleChainId", "metadata", "confirm"],
      additionalProperties: false,
    },
  },
  {
    name: "delete_rule_chain",
    description:
      "Permanently delete a Rule Chain. Irreversible. Requires confirmation to exactly equal DELETE:<ruleChainId>; call only after the user explicitly requests deletion of that specific chain.",
    inputSchema: {
      type: "object",
      properties: {
        ruleChainId: { type: "string", format: "uuid" },
        confirmation: { type: "string" },
      },
      required: ["ruleChainId", "confirmation"],
      additionalProperties: false,
    },
  },
];

function createToolHandlers(client) {
  return {
    async list_rule_chains(args = {}) {
      const page = args.page ?? 0;
      const pageSize = args.pageSize ?? 20;
      if (!Number.isInteger(page) || page < 0) {
        throw new Error("page must be a non-negative integer.");
      }
      if (!Number.isInteger(pageSize) || pageSize < 1 || pageSize > 100) {
        throw new Error("pageSize must be an integer between 1 and 100.");
      }
      const query = new URLSearchParams({
        page: String(page),
        pageSize: String(pageSize),
      });
      return client.request("GET", `/api/ruleChains?${query}`);
    },

    async get_rule_chain(args = {}) {
      assertUuid(args.ruleChainId, "ruleChainId");
      return client.request(
        "GET",
        `/api/ruleChain/${encodeURIComponent(args.ruleChainId)}`,
      );
    },

    async get_rule_chain_metadata(args = {}) {
      assertUuid(args.ruleChainId, "ruleChainId");
      return client.request(
        "GET",
        `/api/ruleChain/${encodeURIComponent(args.ruleChainId)}/metadata`,
      );
    },

    async save_rule_chain(args = {}) {
      if (args.confirm !== true) {
        throw new Error("Set confirm=true only after the user explicitly approves this change.");
      }
      if (
        !args.ruleChain ||
        typeof args.ruleChain !== "object" ||
        Array.isArray(args.ruleChain) ||
        typeof args.ruleChain.name !== "string" ||
        !args.ruleChain.name.trim()
      ) {
        throw new Error("ruleChain must be an object with a non-empty name.");
      }
      const id = args.ruleChain.id?.id;
      if (id !== undefined) {
        assertUuid(id, "ruleChain.id.id");
      }
      return client.request("POST", "/api/ruleChain", args.ruleChain);
    },

    async save_rule_chain_metadata(args = {}) {
      assertUuid(args.ruleChainId, "ruleChainId");
      if (args.confirm !== true) {
        throw new Error("Set confirm=true only after the user explicitly approves this change.");
      }
      if (
        !args.metadata ||
        typeof args.metadata !== "object" ||
        Array.isArray(args.metadata)
      ) {
        throw new Error("metadata must be a JSON object.");
      }
      const body = {
        ...args.metadata,
        ruleChainId: {
          entityType: "RULE_CHAIN",
          id: args.ruleChainId,
        },
      };
      return client.request("POST", "/api/ruleChain/metadata", body);
    },

    async delete_rule_chain(args = {}) {
      assertUuid(args.ruleChainId, "ruleChainId");
      if (args.confirmation !== `DELETE:${args.ruleChainId}`) {
        throw new Error(
          "Deletion blocked. confirmation must exactly equal DELETE:<ruleChainId> after the user explicitly approves deletion.",
        );
      }
      await client.request(
        "DELETE",
        `/api/ruleChain/${encodeURIComponent(args.ruleChainId)}`,
      );
      return { deleted: true, ruleChainId: args.ruleChainId };
    },
  };
}

function send(message) {
  process.stdout.write(`${JSON.stringify(message)}\n`);
}

function mcpError(id, code, message) {
  return { jsonrpc: "2.0", id, error: { code, message } };
}

async function handleMessage(message, handlers) {
  if (!message || message.jsonrpc !== "2.0" || typeof message.method !== "string") {
    if (message?.id !== undefined) {
      send(mcpError(message.id, -32600, "Invalid JSON-RPC request."));
    }
    return;
  }
  if (message.id === undefined) {
    return;
  }

  if (message.method === "initialize") {
    send({
      jsonrpc: "2.0",
      id: message.id,
      result: {
        protocolVersion: message.params?.protocolVersion || "2024-11-05",
        capabilities: { tools: {} },
        serverInfo: { name: "thingsboard-rulechains", version: "1.0.0" },
      },
    });
    return;
  }
  if (message.method === "ping") {
    send({ jsonrpc: "2.0", id: message.id, result: {} });
    return;
  }
  if (message.method === "tools/list") {
    send({ jsonrpc: "2.0", id: message.id, result: { tools } });
    return;
  }
  if (message.method === "tools/call") {
    const name = message.params?.name;
    const handler = handlers[name];
    if (!handler) {
      send(mcpError(message.id, -32602, `Unknown tool: ${name}`));
      return;
    }
    try {
      const result = await handler(message.params?.arguments || {});
      send({
        jsonrpc: "2.0",
        id: message.id,
        result: {
          content: [{ type: "text", text: JSON.stringify(result, null, 2) }],
          isError: false,
        },
      });
    } catch (error) {
      send({
        jsonrpc: "2.0",
        id: message.id,
        result: {
          content: [{ type: "text", text: error.message }],
          isError: true,
        },
      });
    }
    return;
  }
  send(mcpError(message.id, -32601, `Method not found: ${message.method}`));
}

function start() {
  let handlers;
  try {
    const credentials = readCredentials();
    handlers = createToolHandlers(createThingsBoardClient(credentials));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
    return;
  }

  let input = "";
  process.stdin.setEncoding("utf8");
  process.stdin.on("data", (chunk) => {
    input += chunk;
    let newline;
    while ((newline = input.indexOf("\n")) !== -1) {
      const line = input.slice(0, newline);
      input = input.slice(newline + 1);
      if (!line.trim()) continue;
      let message;
      try {
        message = JSON.parse(line);
      } catch {
        send(mcpError(null, -32700, "Parse error."));
        continue;
      }
      void handleMessage(message, handlers);
    }
  });
}

if (require.main === module) {
  start();
}

module.exports = {
  assertUuid,
  createThingsBoardClient,
  createToolHandlers,
  readCredentials,
  tools,
};
