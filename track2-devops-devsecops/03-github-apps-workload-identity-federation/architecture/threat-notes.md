# T2·03: threat notes

| Threat | Example at Larkfield | Control in this lab | Left for later |
|---|---|---|---|
| **Information disclosure:** token in a log | line 4,812 | nothing long-lived to print; one-hour, one-repo token | push protection (T2·11) |
| **Elevation:** a job's token opens everything | classic `repo` scope | app on selected repos; classic tokens restricted | — |
| **Spoofing:** another workflow pretends to be the robot | a copied workflow file | policy matches repo + file + branch + event | — |
| **Spoofing:** an outsider triggers the trusted workflow | `pull_request_target`, `issue_comment` | selected events only | hardened workflows (T2·06) |
| **Tampering:** someone edits the trusted workflow | adds a step that sends the token out | ruleset + CODEOWNERS (T2·02); lockfile (T2·06) | — |
| **Elevation:** an app nobody approved | an OAuth app from two years ago | app access restrictions; owner approval | — |
| **Information disclosure:** a service connection secret | copied from a pipeline variable | federation; no access for all pipelines | managed identity (FF01) |
| **Denial of service:** the switch breaks real jobs | restricting classic tokens on day one | inventory, replace, then restrict, one org at a time | — |

## AI-specific
- [AI attack] A coding assistant can put a token in a commit while "fixing" a script. No standing token means nothing to paste.
- Give an agent its own small app, never a person's token: its actions are then its own in the audit log.
