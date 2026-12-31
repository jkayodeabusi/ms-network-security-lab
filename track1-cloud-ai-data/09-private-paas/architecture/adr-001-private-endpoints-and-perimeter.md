# ADR-001: Private endpoints for the company's path, a perimeter around PaaS, public access off

**Status:** accepted · **Episode:** T1·09 · **Date:** 2026-12-30

## Context
Oakvane's storage, SQL and vault must not be reachable from the internet. Hospitals demand private connectivity.

## Decision: how does the company reach its data stores?
| | A. Firewall with IP rules | B. Service endpoints | C. Private endpoints, public access off (chosen) |
|---|---|---|---|
| Public endpoint | open to listed addresses | still the public endpoint | disabled |
| On-premises clients | by public IP | not covered by endpoint policies | over VPN or ExpressRoute, with DNS forwarding |
| What breaks quietly | a changed IP | traffic to other accounts, without a policy | an unlinked DNS zone |

**C.** Service endpoints are still used on the app subnet, with a policy, for one job: refusing other storage accounts.

## Also decided
- **Private Link service, not peering,** for hospitals. They reach one port of one service, and their address ranges may
  overlap ours. Auto-approval is empty.
- **Perimeter in Enforced mode** on storage and Key Vault. SQL stays out until its support leaves preview.
- **AI Search over a shared private link,** with the indexer set to run in the private environment.

## Consequences
- DNS is now part of the security design. Someone has to own the zones and their links.
- Portal and pipeline access from outside the network stops working. Plan the admin path first.
- Every private endpoint and NAT gateway costs money while it exists.
