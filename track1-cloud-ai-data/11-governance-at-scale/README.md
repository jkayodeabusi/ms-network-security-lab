# T1·11 · Governing Azure Subscriptions at Scale with Management Groups and Azure Policy

**The business (made up):** Ravensworth Freight has 60 subscriptions opened by credit card over five years, and nobody
owns half of them. An audit finds public storage, SQL servers with no auditing and an AI model nobody approved.
The lab rebuilds that in **one** test subscription. The 60 subscriptions are the story, not lab output.

> **COST:** management groups and Azure Policy are free. The lab makes an empty storage account, a SQL server with no
> database, an AI Services account with a model deployment that is never called, and a Log Analytics workspace.
> Tear it down the same day. Regulatory standards beyond the default benchmark need a paid Defender plan: not used here.

> **This moves your subscription** under a new management group, then back at teardown. The assignment at the top is
> Audit only. Deny applies to `rg-t111-landing` and nothing else. Use a test subscription.

> **Status:** run live 2026-12-30. The built-in approved-models rule did not refuse Azure CLI deployments in our
> test (inside the initiative or alone), so a custom rule on the model name does the refusing. The built-in stays in
> the initiative so you can compare. No paid compliance standard was switched on. Break-it run
> and restored the same day (verify: 9 PASS, 0 FAIL). Torn down and read back. Not done:
> portal screenshots (the guide has none) and the Defender regulatory compliance page.

## Who does what
| Piece | Job | What it stops | Hands on |
|---|---|---|---|
| Management groups | One place to set rules | Rules set subscription by subscription | Inheritance |
| Initiative (with two custom definitions) | The rules, one effect switch | Unowned groups, public storage, wrong region, unapproved model, no SQL auditing | Compliance results |
| Audit assignment (top) | Shows the drift | Guessing | The list to fix |
| Deny assignment (landing zone) | Refuses bad requests | New drift | A refusal with a message |
| Modify and deployIfNotExists | Fix what exists | Manual clean-up | Remediation tasks |
| Exemption | A dated exception | Permanent quiet exceptions | An end date |
| Resource lock | Keeps the logs | Accidental delete | |

## Run it
Needs Azure CLI, Owner on a test subscription and Windows PowerShell 5.1 or later.

```powershell
.\scripts\plant-before.ps1
```
```powershell
.\scripts\deploy.ps1
```
Wait 15 minutes, then:
```powershell
.\scripts\remediate.ps1
```
```powershell
.\scripts\try-bad.ps1
```
```powershell
.\scripts\verify.ps1
```
Then [break it](break-it.md), and finish with `.\scripts\teardown.ps1`.

The portal path is in [guide/click-through.md](guide/click-through.md). Pipeline delivery of this Bicep is Track 2
(T2·07), and is not repeated here.
