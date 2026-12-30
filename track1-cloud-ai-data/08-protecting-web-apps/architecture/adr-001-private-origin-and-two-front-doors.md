# ADR-001: The shop has no public endpoint, and each kind of caller gets its own door

**Status:** accepted · **Episode:** T1·08 · **Date:** 2026-12-30

## Context
An online shop before a holiday sale. Bots guess passwords and copy prices. The servers could be reached directly, so
rules at the edge could be walked around.

## Decision 1: how is the origin protected?
| | A. Access restriction by service tag only | B. Service tag and X-Azure-FDID | C. Private Link origin, plus B as a second lock (chosen) |
|---|---|---|---|
| Another customer's Front Door can get in | yes | no | no |
| A public endpoint exists | yes | yes | no |
| Holds if one setting is changed | no | no | yes: shown live at break-it stage 1 |
| Needs Front Door Premium | no | no | yes |

**C.** The second lock does nothing while public access is off. It matters the day someone turns it back on.

## Decision 2: which service fronts what?
| Traffic | Chosen | Why |
|---|---|---|
| Shop and public API, shoppers anywhere | Front Door Premium with WAF | edge in many places, managed rules and Private Link origins |
| Partner portal, one region, our own network | Application Gateway WAF_v2 | regional, TLS and header rewrites inside our design |
| Not HTTP | Load Balancer (not built) | layer 4 |

## Decision 3: one WAF policy or two?
The shop blocks scripted clients (Bot300200, Bot300300). The API's real callers are scripts, so it has its own policy
with the default bot actions, and the token check and per-caller limit happen in API Management.

## Consequences
- Premium has a much higher base fee than Standard. That is the price of managed rules and a private origin.
- Rate limits are approximate. They lower the volume of an attack and don't end it.
- The API Management gateway is public. Its protection is the Front Door ID check and the token.
