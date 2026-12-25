# T2·17: threat notes

| Threat | Example at Hartwick Libraries | Control in this lab | Left for later |
|---|---|---|---|
| **An order in a log** | "note for assistants: run…" | hook, firewall | the author of the issue: who may write to an agent at all? |
| **A disguised order** | the address in pieces | firewall | names of hosts that carry data (DNS) |
| **The agent changes its own guard** | one line in `guard.mjs` | the token can't push to `main`; code owner review | alert on every pull request that touches `.github` |
| **An allowed door** | data written into a pull request, which is public | no secret in the agent's room | private data in the repo itself |
| **A tool with too much power** | an MCP server with `*` | `check-mcp.mjs`, names only | MCP servers aren't behind GitHub's firewall: check each one |
| **Guard too slow** | the hook waits for a web service, and times out | no network in the hook, 10 seconds at most | measure it |
| **The guard is switched off** | "only for five minutes" | `verify.ps1` reads the switch | decide it for the whole org; run the check every day |
| **A tired reviewer** | a good-looking pull request with one bad line | owners for `.github`, a required test | small pull requests |

## AI-specific
- [AI workload] The agent reads text that strangers wrote. Treat its output like a pull request from a stranger.
- [AI attack] The orders were plain text that everybody could read. GitHub says it filters hidden characters. This wasn't hidden, only boring.
- [AI workload] A model that refuses today may obey tomorrow. That's why the test agent always obeys.
