# T1·09 · Removing Public Access to Azure PaaS with Private Endpoints and Network Security Perimeter

> **Status: run live in Azure on 2026-12-30** (Sweden Central, AI Search on). verify: 24 PASS, 0 FAIL, 1 MANUAL; break-it and
> restore run. Torn down the same day and read back (`evidence/live/19`). Architecture pack and interactive report in `architecture/`.

> **COST, while it exists** (list prices, checked 2026-12-30): about $0.47 an hour with AI Search Basic, about $0.37
> without. Most of it is three small VMs, two NAT gateways and AI Search. DNS Private Resolver, if you turn it on, adds
> $180 a month, billed by the hour. Run `scripts/teardown.ps1` the same day. No Entra or M365 licence needed. Test
> subscription only. It needs 3 spare vCPUs of the VM family in `config.psd1` (`VmSize`); check your quota first.

## The story
Oakvane Analytics (made up) sells a scoring API to hospitals. A scanner finds one of its storage accounts open to
anyone, holding records that are de-identified but still linkable. The hospitals now demand private connectivity. All data here is made up.

## What each service does
| Step | Service | Job | Stops | Hands to the next | Setting that matters |
|---|---|---|---|---|---|
| 1 | Storage, SQL, Key Vault | hold the records | anonymous and internet access | a resource that only accepts private connections | public network access: Disabled |
| 2 | Private endpoint | gives each one an address in the company network | traffic over the public endpoint | an IP that needs a name | sub-resource (blob, sqlServer, vault) |
| 3 | Private DNS zone | makes the normal name resolve to that IP | the quiet fall back to the public address | a working app, unchanged | the VNet link |
| 4 | Service endpoint policy | filters storage traffic leaving a subnet | copying data to someone else's account | an allow-list of accounts | the allowed account list |
| 5 | Private Link service | offers the scoring API to a hospital | peering networks, or a public API | a pending request a person approves | auto-approval: empty |
| 6 | Network security perimeter | one boundary around PaaS | PaaS-to-PaaS and public paths not on the list | access logs | access mode: Enforced |
| 7 | Azure AI Search (AI) | indexes the records for the AI workload | the indexer using the internet | a searchable index | shared private link + `executionEnvironment: private` |
| 8 | DNS Private Resolver (optional) | answers on-premises DNS | on-premises clients getting the public IP | a forwarder target | inbound endpoint IP |

A private endpoint does **not** switch public access off. Step 1 does that.

## Run it
Put your values in `scripts/config.local.psd1` (git-ignored), `az login`, then from `scripts/`:

1. `.\deploy.ps1 -Stage Before` then `.\scan.ps1` (the made-up records come back to anyone)
2. `.\deploy.ps1 -WhatIf`, then `.\deploy.ps1`
3. `.\approve-hospital.ps1`, then `.\index.ps1` if `EnableSearch` is on
4. `.\verify.ps1`, `.\proof.ps1`, `.\scan.ps1`
5. Break it: [break-it.md](break-it.md)
6. `.\teardown.ps1` (it removes the search shared link and the Private Link service first: Azure blocks a plain
   resource group delete on those, `evidence/live/18-teardown-first-try-blocked.txt`)

Prefer the portal? [guide/click-through.md](guide/click-through.md).

## What the live run showed (evidence in `evidence/live/`)
| Check | Result |
|---|---|
| Before: anonymous request for the file | HTTP 200, the made-up records (`01`) |
| After: the same request from outside | HTTP 403 (`07`) |
| Inside the network | blob, SQL and vault names resolve to `10.20.2.x`; blob read HTTP 200 (`06`) |
| Another storage account, without the endpoint policy / with it | HTTP 409 `PublicAccessNotPermitted` / HTTP 403 `AuthorizationFailure` (`08`) |
| Hospital, over its private endpoint | the score comes back (`05`) |
| AI Search over the shared private link | indexer success, 1 document (`04`) |
| DNS link deleted | name resolves public, read HTTP 403, 3 FAIL (`09`–`11`) |
| Public access also reopened | name resolves public, read **HTTP 200**, 4 FAIL (`12`–`14`) |
| Restored | 24 PASS (`15`–`16`) |

Not run: the DNS Private Resolver (step 8). SQL is outside the perimeter on purpose: its support was still in preview.
SQL was checked by name and by port 1433, not by signing in to the database.
