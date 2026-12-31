# T1·15 click-through (Azure and Foundry portals)

Screenshots are from the live run on 2026-12-30, after `deploy.ps1`, with private values blurred. Portal labels move; if yours differ, look for the same setting names. The path to each page is written as search, then service, then left menu.

The quickest way to get the resources is `deploy.ps1`. These steps show where each control lives and how to set it by hand.

## Step 1 · The gateway signs in as itself
Code: `bicep/modules/gateway.bicep` (`identity`, role assignment), `bicep/policies/chat.xml`
1. Search **API Management services** → your instance → left menu **Security → Managed identities** → **System assigned**: On.
2. Search **Foundry** → your resource → **Access control (IAM)** → **Add role assignment** → **Cognitive Services User** → member: the API Management identity.
3. API Management → **APIs → Tideline chat model → All operations** → policy code editor: `set-backend-service` and `authentication-managed-identity`.

![API Management managed identity, system assigned, On](img/t1-15-step-01-gateway-identity.png)

![Cognitive Services User assigned to the gateway identity on the Foundry resource](img/t1-15-step-01-role-assignment.png)

![Chat API policy: content safety, token limit, backend and managed identity](img/t1-15-step-02-chat-policy.png)

## Step 2 · Screen prompts at the gateway
Code: `chat.xml`, `llm-content-safety`
1. API Management → **APIs → Backends** → `content-safety`: URL ends `.cognitiveservices.azure.com`, authorization = managed identity.
2. In the chat API policy, add `llm-content-safety` with `shield-prompt="true"`.

![Backends content-safety and model](img/t1-15-step-02-backends.png)

## Step 3 · No keys
Code: `bicep/modules/ai.bicep`, `disableLocalAuth`
1. Portal only shows this, it has no toggle: your Foundry resource → **Overview → JSON View** → `disableLocalAuth: true`. Set it with the template.

![Resource JSON showing disableLocalAuth true](img/t1-15-step-03-local-auth-off.png)

## Step 4 · Guardrail on the model
Code: `ai.bicep`, `raiPolicies`
1. Foundry portal (ai.azure.com) → project `tideline-assistant` → **Guardrails** → create one with **Jailbreak** and **Indirect prompt injection** set to block, on user input.
2. Assign it to the `chat` deployment.

![t115-guardrail applied to the chat deployment, Jailbreak and Indirect prompt injections set to Block](img/t1-15-step-04-guardrail.png)

## Step 5 · Token budget
Code: `chat.xml`, `llm-token-limit`
1. In the chat API policy, add `llm-token-limit` with `counter-key` = the subscription ID.

The `llm-token-limit` line is line 14 of the chat policy shown in step 1.

## Step 6 · Bills only for their owner
Code: `bicep/policies/billing.xml`
1. API Management → **APIs → Tideline billing** → policy: the `choose` block compares the requested customer with `context.Subscription.Name`.

![Billing policy: 403 when the requested customer is not the caller](img/t1-15-step-06-billing-policy.png)

## Step 7 · Defender for AI Services (paid, subscription wide)
Code: `scripts/deploy.ps1`
1. Search **Microsoft Defender for Cloud** → **Environment settings** → your subscription → **AI services**: On → **Settings** → **Enable user prompt evidence**: On.
2. After the attack run, look in **Security alerts**. Alerts take a while to arrive.

![Defender plans: AI Services On](img/t1-15-step-07-ai-plan-on.png)

![Suspicious prompt evidence On](img/t1-15-step-07-prompt-evidence.png)

![Security alerts filtered to the lab: none yet](img/t1-15-step-07-no-alerts-yet.png)
*No alert had arrived at capture time.*

## Step 8 · Data and AI security dashboard (portal only, needs Defender CSPM)
1. **Microsoft Defender for Cloud** → **Data and AI security** (under Cloud Security): the AI resources found.

No screenshot: Defender CSPM was off on this subscription when the lab ran, so this step was not run.

## Teardown
`scripts/teardown.ps1`. By hand: delete `rg-t115-ai-app`, then purge the deleted API Management instance and AI account, and set **AI services** back to what it was.
