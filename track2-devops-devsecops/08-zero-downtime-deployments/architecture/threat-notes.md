# T2·08: threat notes

| Threat | Example at Tiffin Lane | Control in this lab | Left for later |
|---|---|---|---|
| **Denial of service:** our own release | a rename under a running app | expand and contract | — |
| **Denial of service:** a build that can't start | an error page counted as warm | warm-up statuses = 200; the gate | — |
| **Elevation:** a shortcut around the gate | `panic-swap.yml` | the setting on the app stops the swap whoever starts it | restrict who can add workflows (T2·02, T2·06) |
| **Tampering:** someone lowers the gate's limits | "just allow 5% errors today" | `gates/` is owned in CODEOWNERS | a ruleset that requires the review (T2·02) |
| **Tampering:** someone flips a flag in production | a feature opened to everyone | Entra only, no access keys; the store keeps a history | alert on flag changes |
| **Repudiation / tampering:** resources changed by hand | a deleted alert rule | stack with `denyDelete` at subscription scope | `denyWriteAndDelete` with an excluded group |
| **Tampering:** what is inside the build | a bad package | not covered here | T2·09 |
| **Information disclosure:** the staging slot is public | an unreleased feature found by its URL | nothing: the lab leaves it open | access restrictions on the slot |

## AI-specific
- [AI defender] An assistant can read builds and test results through an MCP server and propose a stricter gate in a pull request. A
  person merges it. The running gate compares numbers and never asks a model.
