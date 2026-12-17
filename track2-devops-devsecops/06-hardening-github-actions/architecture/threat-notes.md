# T2·06: threat notes

| Threat | Example at Quillstack | Control in this lab | Left for later |
|---|---|---|---|
| **Tampering:** moved tag | `setup-tool@v1` re-pointed to new code (tj-actions, March 2025) | lockfile; SHA pinning; Require lockfile | artifact attestations (T2·09) |
| **Tampering:** known-bad action | a compromised action still allowed | allowed list + `!` block entry | — |
| **Information disclosure:** secrets in reach | `write-all`, repo secrets in every step | read default, per-job permissions, release environment with reviewer | OIDC to the cloud (T2·07) |
| **Elevation of privilege:** fork code with your token | `pull_request_target` + checkout of the fork | `pull_request`; approval for outsiders; default block; checkout v7 refusal | — |
| **Tampering:** script injection | issue title runs as shell | env var + quotes | CodeQL for Actions workflows (T2·12) |
| **Elevation of privilege:** prompt-injected agent | issue body tells the agent to use its write token | agent job has no token; separate job applies allowlisted labels only | safe outputs (T2·18) |
| **Persistence:** shared runner | attacker files left on a self-hosted runner | hosted runners; self-hosted none; ARC ephemeral if you must | — |
| **Lateral movement:** runner in your network | a job reaches internal services | Azure private networking: delegated subnet, NSG 443 out | Azure Firewall FQDN rules |

## AI-specific
- Prompt injection is not fixed by escaping: an env var stops the shell, not the model. Remove the agent's tools and
  secrets instead, and let a deterministic job decide (Rule of Two, facts H6).
