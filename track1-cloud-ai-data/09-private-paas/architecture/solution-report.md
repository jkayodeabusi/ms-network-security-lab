# T1·09 · Removing Public Access to Azure PaaS with Private Endpoints and Network Security Perimeter

**Solution report** · status: **run live on 2026-12-30, then torn down.**

| | |
|---|---|
| **Company** | Oakvane Analytics, sells a scoring API to hospitals (fictional) |
| **Who asks** | The hospitals, after a scanner finds an open storage account |
| **The problem** | de-identified, but linkable, records are readable by anyone |
| **What must stay true** | the records are never reachable from the internet, and the company still reads them |
| **Track and tags** | Track 1 · Networking · AZ-700, SC-500 |

## Before and after
| | Before | After |
|---|---|---|
| Anonymous request for the file | HTTP 200 | HTTP 403 |
| Name of the storage account inside the network | public address | `10.20.2.x` |
| Copy to someone else's account | not filtered | refused |
| Hospital reaches the API | would need a public API or peering | its own private endpoint, approved by a person |
| AI index reads the records | over the public endpoint | over a shared private link |

## Every service and its job
| Service | Its job | What it stops | The one setting |
|---|---|---|---|
| Storage, SQL, Key Vault | hold the records | internet access | public network access: Disabled |
| Private endpoint | an address in the company network | traffic over the public endpoint | the sub-resource |
| Private DNS zone | the usual name resolves to that address | the quiet fall back to public | the VNet link |
| Service endpoint policy | filter storage traffic from a subnet | copying data out | the allowed account list |
| Private Link service | offer the API to a hospital | peering, or a public API | auto-approval: empty |
| Network security perimeter | one boundary round PaaS | public paths not on the list | access mode: Enforced |
| Azure AI Search | index the records | the indexer using the internet | `executionEnvironment: private` |
| DNS Private Resolver (not run) | answer on-premises DNS | on-premises clients getting the public address | inbound endpoint |

## What the live run showed
24 PASS, 0 FAIL, 1 MANUAL. With the DNS link deleted the name resolved public and the read failed with HTTP 403. With
public access reopened as well, the read returned HTTP 200 over the public path, with the private endpoint still there.
Both were restored to 24 PASS.

## Limits
The DNS Private Resolver was not run, so there is no on-premises test. SQL is outside the perimeter and was checked by
name and port, not by signing in. The scoring API is a made-up server with no authentication of its own.
