# T1·11 in the Azure portal

> **No screenshots:** the lab was run live from the command line and torn down before the portal was captured.
> The output of each step is in `../evidence/live/`.

Run `scripts\plant-before.ps1` first. Use the search box at the top of the portal for each service.

| Step | Click path | Set | Code |
|---|---|---|---|
| 1 | Search **Management groups** > **Create** | `t111-ravensworth`, then `t111-landingzones` under it, then `t111-corp` under that | `deploy.ps1` Step 1 |
| 2 | Management groups > `t111-corp` > **Subscriptions** > **Add** | Your test subscription. Note where it was | `deploy.ps1` Step 2 |
| 3 | Search **Policy** > **Definitions** > **+ Policy definition** | Location `t111-ravensworth`; name *T1-11 Resource groups need an owner tag*; rule from the Bicep | `guardrails.bicep` Step 3 |
| 4 | Policy > Definitions > **+ Initiative definition** | Location `t111-ravensworth`; add the four built-ins and two custom ones (the second denies `accounts/deployments` whose `model.name` is not approved; rule in the Bicep); one `effect` parameter | `guardrails.bicep` Step 4 |
| 5 | Policy > **Assignments** > **Assign initiative** | Scope `t111-ravensworth`; effect **Audit** | `guardrails.bicep` Step 5 |
| 6 | Assignments > Assign initiative | Scope `rg-t111-landing`; effect **Deny**; add a non-compliance message | `landing.bicep` Step 6 |
| 7 | Assignments > Assign policy | *Inherit a tag from the resource group if missing*; tag `costCenter`; system identity; then **Remediation** > create task | `landing.bicep` Step 7 |
| 8 | Assignments > Assign policy | *Configure SQL servers to have auditing enabled to Log Analytics workspace*; then create a remediation task | `landing.bicep` Step 8 |
| 9 | Policy > Assignments > *T1-11 Guardrails (landing zone)* > **Create exemption** | Scope the old storage account; **Waiver**; end date 14 days out; only the storage rule | `landing.bicep` Step 9 |
| 10 | The Log Analytics workspace > **Settings** > **Locks** > **Add** | `t111-keep-logs`, Delete | `landing.bicep` Step 10 |
| 11 | Policy > **Compliance**; then search **Microsoft Defender for Cloud** > **Regulatory compliance** | Read only. Do not turn on a paid plan | `verify.ps1` |

Proof: create a storage account in `rg-t111-landing` with anonymous blob access on. The portal refuses it at
**Review + create** and shows your non-compliance message.
