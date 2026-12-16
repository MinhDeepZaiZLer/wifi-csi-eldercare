# ThingsBoard Rule Chain MCP

This local MCP server exposes narrowly scoped Rule Chain tools:

- `list_rule_chains`, `get_rule_chain`, and `get_rule_chain_metadata` are read-only.
- `save_rule_chain` and `save_rule_chain_metadata` require `confirm: true`.
- `delete_rule_chain` requires `confirmation` to equal `DELETE:<ruleChainId>`.

It reads the ThingsBoard URL and API key from the existing
`mcpServers.thingsboard.env` entry in the Copilot MCP config. It does not print
the key or accept arbitrary URLs/REST paths.

The API key must have permission to access Rule Chains. Keep it local, rotate
any key that has been exposed, and restart VS Code after changing the MCP config.

## Test

```powershell
node --test tools\thingsboard_rulechains\server.test.js
```
