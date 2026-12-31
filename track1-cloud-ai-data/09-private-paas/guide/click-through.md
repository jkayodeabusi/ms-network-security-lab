# T1·09 click-through (Azure portal)

> Screenshots show the lab as the code built it on 2026-12-30; the portal path has not been clicked through end to end.
> Portal labels move; if yours differ, look for the same setting names. Test subscription only, made-up data.

Resource group `rg-t109-oakvane`. Code lines are in `bicep/main.bicep` unless named.

**Step 0 · See the problem.** Storage accounts → create one with anonymous blob access allowed, a container
`records` with access level **Blob**, and upload a made-up CSV. Open its URL in a private window: it downloads.
Code: `deploy.ps1 -Stage Before`, then `scan.ps1`.

![Before the fix, an anonymous request returns the made-up records (HTTP 200)](img/t1-09-step-00-open.png)

**Step 1 · Close the data stores.** For each of the storage account, SQL server and key vault: open it →
**Networking** → Public network access **Disabled** → Save. Storage → **Configuration**: anonymous access and
account key access **Disabled**. SQL: Microsoft Entra-only authentication. Code: `// Step 1`.

![Storage: public network access Disabled, in the perimeter, Enforced](img/t1-09-step-01-storage.png)

![SQL server: public network access disabled](img/t1-09-step-01-sql.png)

![Key vault: public access disabled](img/t1-09-step-01-vault.png)

**Step 2 · Private endpoints.** Search **Private Link** → **Private endpoints** → **Create**, once each for blob,
SQL server and vault, into subnet `snet-endpoints`. Code: `modules/private-endpoint.bicep`.

![Four private endpoints: blob, SQL, vault and the hospital](img/t1-09-step-02-endpoints.png)

**Step 3 · Private DNS.** On each endpoint's **DNS** tab pick "Integrate with private DNS zone: Yes". Then
Private DNS zones → the zone → **Virtual Network Links**: the company network is listed.
Code: `modules/private-endpoint.bicep`. Proof: `proof.ps1`.

![The blob zone is linked to the company network](img/t1-09-step-03-links.png)

![The names resolve private inside the network and public outside it](img/t1-09-step-03-proof.png)

**Step 4 · Service endpoint policy.** Search **Service endpoint policies** → Create → Microsoft.Storage → allow only
your account → associate with `snet-probe` (service endpoint Microsoft.Storage on). Code: `modules/network.bicep`.

![The service endpoint policy allows one storage account](img/t1-09-step-04-policy.png)

**Step 5 · Private Link service.** Search **Private Link** → **Private link services** → Create → the internal
Standard load balancer, NAT subnet `snet-pls`, visibility your subscription, auto-approval **none**. In the hospital
network create a private endpoint by resource alias. Back on the service → **Private endpoint connections** → select →
**Approve**. Code: `modules/private-link-service.bicep`, `approve-hospital.ps1`.

![The hospital connection, approved by a person](img/t1-09-step-05-approve.png)

**Step 6 · Perimeter.** Search **Network security perimeters** → Create, profile `data`, associate the storage account
and key vault, then set each association to **Enforced**. Code: `modules/perimeter.bicep`.

![Storage and key vault in the perimeter, Enforced](img/t1-09-step-06-nsp.png)

**Step 7 · AI Search.** Search service (Basic) → **Networking** → **Shared private access** → add the storage
account, sub-resource `blob`. Storage → Networking → approve the pending connection. Grant the search identity
**Storage Blob Data Reader**. Import the data, then set the indexer's `executionEnvironment` to `private` in its JSON.
Code: `// Step 7`, `index.ps1`.

![The search shared private link, approved](img/t1-09-step-07-shared.png)

**Step 8 · On-premises names (optional, billed).** Search **DNS private resolvers** → Create → inbound endpoint in
`snet-resolver`. Point your on-premises conditional forwarder for the public zone names at its IP. Code: `// Step 8`. Not run, so there is no screenshot.

Check either path with `scripts/verify.ps1`.
