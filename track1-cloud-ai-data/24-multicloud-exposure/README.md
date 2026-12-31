# T1-24 - Managing Multicloud Exposure Across Azure, AWS and GCP with Defender for Cloud

**Status: live run in progress (2026-12-30).** Deployed and both AWS accounts connected; `verify.ps1` shows 0 FAIL. **No attack path has appeared yet**, and the break-it and fix have not been run.

Copperwick Media (made up) runs a newsletter signup server in AWS and keeps subscriber data in Azure. The server is open to the internet and holds the storage account's key in a plain file. The AWS team sees a web server, the Azure team sees a private storage account, and neither sees that one opens the other.

**This lab is deliberately vulnerable.** Use test accounts only. It holds made-up data and nothing else.

## COST

| Item | What bills | Note |
|---|---|---|
| Defender CSPM | per billable resource, **on the whole Azure subscription and each connected AWS account** | 30-day trial if unused. Off by default (`EnableCspm`). Storage accounts, VMs, databases and EC2 instances count, not only the lab's |
| EC2 `t3.micro` + public IPv4 | by the hour | delete it with `teardown.ps1` |
| Agentless scanning | AWS disk snapshots while a scan runs | small |
| Storage account | a few kilobytes | |
| AI Services account | no model is deployed | |

## What each part does

| Step | Service | Its job | Stops | Hands on | Setting that matters |
|---|---|---|---|---|---|
| 1 | Defender CSPM | builds one graph from all clouds | three teams each seeing a third | the security graph | agentless scanning **on** |
| 2 | Azure Storage | holds the target | nothing yet | the key | `allowSharedKeyAccess` |
| 3 | AWS connector | reads the AWS account | blind spots | AWS resources in the graph | connect **every** account |
| 4 | Agentless secrets scanning | finds the key on the server's disk | a secret nobody knows about | a finding that names the target | Defender CSPM on **both** ends |
| 5 | Attack path analysis | joins exposure, secret and target | fixing by severity list | one path to break | the path needs an internet entry point |
| 6 | AI security posture | lists the AI endpoint | an AI service nobody listed | a recommendation | `disableLocalAuth` |
| 7 | The fix | breaks the path | the takeover | a closed path | keys off, port closed |

GCP connects the same way. It's a portal step in the guide and has not been run.

## Run it

You need the Azure CLI with Bicep, the AWS CLI, Owner on a test Azure subscription, two AWS test accounts, and Windows PowerShell 5.1 or later.

1. Copy `scripts/config.local.example.psd1` to `config.local.psd1` and fill it in. Set `EnableCspm = $true` only if you accept the cost.
2. `.\scripts\deploy.ps1 -WhatIf`, then `.\scripts\deploy.ps1`
3. Connect both AWS accounts: [guide step 3](guide/click-through.md)
4. `.\scripts\attack.ps1 -Label before`
5. `.\scripts\verify.ps1` (step 5 shows WAIT until the scans finish; allow up to 24 h)
6. [break-it.md](break-it.md)
7. `.\scripts\deploy.ps1 -Fix`, `.\scripts\attack.ps1 -Label after`, `.\scripts\verify.ps1 -Fixed`
8. `.\scripts\teardown.ps1`

## Lab shortcuts, said plainly

- `attack.ps1` does not break into the server. It takes the same connection string from Azure and tries it, which shows what the key is worth, not how it would be stolen.
- The port 80 rule is open to the world on purpose. There is no SSH and no instance role.
- The connection string is in the instance's user data as well as the file. Anyone who can read user data in that AWS account can read it.

## Not in this lab

- **AI agents** (Bedrock, Vertex AI, Foundry): since 2026-07-01 agent discovery and posture need a Microsoft Agent 365 licence. The AI beat here is the AI service endpoint.
- **External attack surface scans:** Defender CSPM includes an outside-in integration; no separate EASM resource is created.
- **Defender for Servers:** not turned on.
