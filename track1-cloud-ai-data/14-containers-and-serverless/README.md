# T1·14 · Securing AKS, Container Apps and Azure Functions with Defender for Containers

Track 1 · Cloud, AI and Data Security. The video: the same title on SecureTechWithJKA.

**Status: run live on 2026-12-30 and torn down the same day** (test subscription). Output in `evidence/live/`, portal screenshots in [guide/click-through.md](guide/click-through.md).

| Test | Result |
|---|---|
| Healthy | 22 PASS, 0 FAIL, 1 MANUAL (23 after the sensor was added) |
| Privileged hostPath pod, public image, call from another namespace | all refused |
| Break-it (effect `Disabled`) | 5 FAIL; the pod ran and listed the node's `/etc/kubernetes` |
| Restored | 23 PASS, 0 FAIL, 1 MANUAL |
| Defender | test alert within about 2 minutes; privileged and sensitive-mount alerts from the break-it |

**Not shown live:** image vulnerability findings (none had appeared) and the gated deployment Deny rule.

> **COST** AKS nodes (2 small ones), ACR Premium, a private endpoint and a load balancer bill by the hour.
> **Defender for Containers** is billed per node vCore, applies to the whole subscription, and is off unless you set
> `EnableDefenderForContainers`. Run in a **test subscription** and run `teardown.ps1` the same day.

## The problem
Quillfern AI (fictional) serves a fine-tuned model on AKS. Someone deploys an inference image straight from a public
registry. It runs privileged, with the node's disk mounted, under cluster-admin. Who checks an image before it runs?

## What hands off to what
| Step | Service | Its job here | Hands to |
|---|---|---|---|
| 1 | Container Registry (private endpoint, no admin user) | The only place images come from | A name the policy can trust |
| 2 | Azure Policy for AKS | Refuses privileged pods, hostPath, outside images | Only allowed pods reach the cluster |
| 2 | Defender for Containers | Scans images, watches running containers, can gate deployments | Findings and alerts |
| 3 | AKS (private, Entra sign-in, workload identity, network policy) | Runs the model; only the front end may call it | An identity with no secret |
| 4 | Container Apps | Front end, internal ingress, pulls by identity | Requests inside the network |
| 5 | Azure Functions | Webhooks: sign-in required, network denied by default | A checked caller |
| 6 | Logic Apps | Opens the ticket; own identity, limited callers | A record |

## Run it
1. Copy the values you need into `scripts/config.local.psd1` (git-ignored): `TenantId`, `SubscriptionId`,
   `AllowedCallerCidr`, and `EnableDefenderForContainers = $true` if you want Step 2's Defender half.
2. `.\scripts\deploy.ps1 -WhatIf`, then `.\scripts\deploy.ps1`
3. `.\scripts\attack.ps1` and `.\scripts\verify.ps1`
4. `.\scripts\test-alert.ps1` (needs Defender on)
5. `.\scripts\teardown.ps1`

Portal path: [guide/click-through.md](guide/click-through.md). Break it: [break-it.md](break-it.md).

## Learned in the live run
- Turning the Defender plan on did **not** put the sensor on the cluster. The Bicep now sets it (`aks.bicep`), and the
  workspace must exist before AKS is validated.
- The policy change reached the cluster in about 15 minutes when disabling, about 8 when restoring.
- Check VM quota first: `az vm list-usage -l <region>`. This subscription had none for DSv5, so the lab uses `D2s_v6`.

## Not built, and why
- **Image signing on AKS:** Image Integrity is preview and audit-only. Don't rely on it to block.
- **ACR quarantine:** preview.
- **Azure Container Instances:** same pattern as Container Apps (managed identity, private network); not repeated.
