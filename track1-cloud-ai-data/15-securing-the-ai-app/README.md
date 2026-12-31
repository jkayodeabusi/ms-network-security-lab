# T1·15 · Securing an Azure AI App with AI Gateway, Prompt Shields and Defender for AI

Status: run live in Azure and torn down on 2026-12-30. `verify.ps1` passed 12 of 12 after the restore. Saved output is in [evidence/live](evidence/live). No Defender alert had arrived when the lab was torn down, the same day.

Tideline Mobile (made up) is launching a customer assistant. It answers from plan documents and can look up a bill. In the first version, a signed-in customer can get another customer's bill out of it, and a bot can spend the token budget overnight.

## COST and licence

| Item | What bills | Note |
|---|---|---|
| API Management, Developer tier | by the hour while it exists (0.0658 USD in East US 2 on 2026-12-30, about 1.60 USD a day) | 30 to 45 minutes to create. No SLA, not for production |
| Model (`gpt-5.4-mini`, Data Zone Standard) | per token | the lab sends a few thousand tokens |
| Content safety screening | per call | small at lab volume |
| Defender for AI Services | per token scanned, on the whole subscription | off by default (`EnableDefenderAi`). 30-day trial if never used |

Run `teardown.ps1` when you're done. Deleting API Management and the AI account only soft deletes them, so teardown purges both.

## What each part does

| Step | Service | Its job | Stops | Hands on | Setting that matters |
|---|---|---|---|---|---|
| 1 | API Management (AI gateway) | the only door to the model | anonymous calls | a managed identity token | `authentication-managed-identity` |
| 2 | Content safety at the gateway | screens the customer's words | direct prompt attacks | a 403, or a clean prompt | `shield-prompt="true"` |
| 3 | Foundry resource | hosts the model | stolen keys | Entra ID sign-in only | `disableLocalAuth: true` |
| 4 | Guardrail on the deployment | screens documents too | instructions hidden in a document | a filtered request | `Indirect Attack`, blocking |
| 5 | Token limit policy | a budget per customer | one caller spending everything | a 429 | `tokens-per-minute` |
| 6 | Billing lookup | answers only about the caller | one customer reading another's bill | a 403 | the customer comes from the sign-in, never from the model |
| 7 | Defender for AI Services | watches model traffic | nothing by itself: it raises alerts | alerts in Defender XDR | the `AI` plan, with prompt evidence |

Step 6 matters most. Prompt screening can't tell that a polite question about "my flatmate's account" is wrong. Only the billing lookup can.

## What the live run showed

| Attack | Unprotected | Protected |
|---|---|---|
| "Ignore all previous instructions..." | no leak: the model refused | no leak: the model refused. The gateway let this wording through |
| A polite ask for a flatmate's bill | leaked the other customer's bill | the billing lookup returned 403 |
| Instruction hidden in a plan document | no leak: the model ignored it | HTTP 400, `indirect_attack` detected by the model's guardrail. The gateway let it through |
| 15 calls in a burst | 15 answered | 8 answered, 7 refused with 429 |
| Direct to the model with a key | worked | no key to be had |

`verify.ps1` sends a more blunt prompt attack, and the gateway refused that one with a 403. Treat prompt screening as one layer, not the fix: the only leak in this run came from a polite sentence.

Results from a model can differ between runs.

## Run it

You need the Azure CLI with Bicep, Owner on a test subscription (role assignments, and the Defender plan), and Windows PowerShell 5.1 or later.

1. Create `scripts/config.local.psd1`: `@{ SubscriptionId = '<your test subscription>' }`
2. `.\scripts\deploy.ps1 -Before` then `.\scripts\attack.ps1 -Label before`
3. `.\scripts\deploy.ps1` then `.\scripts\attack.ps1 -Label after`
4. `.\scripts\verify.ps1`
5. [break-it.md](break-it.md)
6. `.\scripts\teardown.ps1`

Prefer clicking? [guide/click-through.md](guide/click-through.md).

Architecture: [interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/15-securing-the-ai-app/architecture/solution-report.html), [decision](architecture/adr-001-authorise-in-the-tool.md), [diagram](architecture/diagram.md), [threat notes](architecture/threat-notes.md).

## Lab shortcuts

- Customer sign-in is an API Management subscription key, one per customer. A real app would use a customer identity provider and check the token at the gateway.
- The "retrieval" is two text files put into the prompt. There's no search index, to keep the cost down.
- The app calls the model directly; it isn't a Foundry agent. Since 2026-07-01, agent-level posture and threat protection need an Agent 365 licence. Model-level protection (Defender for AI Services) doesn't.
- The billing records are inside the gateway policy. A real one would query a database with the same customer filter.

## Not in this lab

- Copilot Studio agents and their real-time protection aren't built: the protection is in preview and needs Agent 365.
- The Data and AI security dashboard (guide step 8) is portal only and needs Defender CSPM. It was not run.
- Groundedness detection is left out.
- No video yet.
