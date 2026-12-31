# T1·14 · Click-through guide (Azure portal)

Screenshots are from the live run on 2026-12-30, with IDs, addresses and the account hidden. Steps marked *portal only* have no script; I found
no supported command for them as of 2026-12-30.

Sign in at portal.azure.com on your **test subscription**. Resource group: `rg-t114-quillfern`, region Sweden Central.

![Everything the lab creates, in one resource group](img/t1-14-step-00-resource-group.png)

## Step 1 · Container registry (`bicep/modules/registry.bicep`)
1. Search **Container registries** > **Create**. SKU **Premium**.
2. Registry > **Settings** > **Access keys**: **Admin user** off.
3. Registry > **Settings** > **Networking**: **Public access** disabled, then **Private access** > add a private
   endpoint in `snet-pe` with private DNS integration.
4. Import images with `az acr import` (no portal button; see `scripts/deploy.ps1`).

![Registry access keys: admin user off](img/t1-14-step-01-admin-user-off.png)

![Registry networking: public access disabled](img/t1-14-step-01-public-access-disabled.png)

## Step 2 · Defender for Containers and admission rules (`bicep/modules/policy.bicep`)
1. **Microsoft Defender for Cloud** > **Environment settings** > your subscription > **Containers**: On. **Paid.**
2. **Settings**: Defender sensor, **Security gating**, Registry access with **Security findings**: On.
3. **Policy** > **Definitions**: assign to the resource group, effect **Deny**:
   *Kubernetes cluster should not allow privileged containers*; *... pods should only use allowed volume types*
   (leave `hostPath` out); *... containers should only use allowed images* (your registry and `mcr.microsoft.com`).
4. *Portal only:* **Defender for Cloud** > **Environment settings** > **Security rules** > **Gated deployment** >
   **Add rule**: action **Deny**, scope the lab cluster, high and critical vulnerabilities. Scans can take hours.

![Defender plans: Containers on](img/t1-14-step-02-defender-plan.png)

![The three T1-14 policy assignments on the resource group](img/t1-14-step-02-policy-compliance.png)

The gated deployment rule (item 4) was not configured in this run, so it has no screenshot.

## Step 3 · AKS (`bicep/modules/aks.bicep`, `model-identity.bicep`, `k8s/model-server.yaml`)
1. **Kubernetes services** > **Create**: private cluster; **Microsoft Entra ID authentication with Kubernetes RBAC**,
   your admin group; local accounts off.
2. **Networking**: Azure CNI Overlay, **Cilium** data plane and network policy.
3. **Integrations**: Azure Policy on. **Security**: OIDC issuer and workload identity on.
4. Create the managed identity, add a **Federated credential** for `system:serviceaccount:model:model-server`, and give
   it **Storage Blob Data Reader** on the `weights` container.
5. Cluster > **Run command**: apply `model-server.yaml`.

![Cluster properties: private cluster, Entra sign-in with Kubernetes RBAC, local accounts disabled, Cilium](img/t1-14-step-03-aks-properties.png)

## Step 4 · Container Apps (`serverless.bicep`)
**Container Apps** > **Create**: environment in `snet-apps`; **Ingress** limited to the environment; registry sign-in
with a **managed identity** that has **AcrPull**.

![Container App ingress limited to the environment](img/t1-14-step-04-ingress-internal.png)

## Step 5 · Function app
**Function App** > Flex Consumption. **Authentication** > add Microsoft, **Require authentication**, HTTP 401.
**Networking** > **Access restriction**: unmatched rule **Deny**, allow only your caller range.

![Function app requires authentication and returns 401](img/t1-14-step-05-authentication.png)

![Function app public access with access restrictions](img/t1-14-step-05-access-restrictions.png)

## Step 6 · Logic App
**Logic app (Consumption)** > **Identity**: system assigned on. **Workflow settings** > **Access control**: allowed
inbound IP ranges for triggers and run history.

![Logic App limited to specific caller IP ranges](img/t1-14-step-06-allowed-callers.png)

## Prove it
`.\scripts\verify.ps1` and `.\scripts\attack.ps1`, whichever path you took. Alerts: **Defender for Cloud** >
**Security alerts**.

![Defender for Cloud alerts raised on the cluster during the run](img/t1-14-step-02-defender-alerts.png)
