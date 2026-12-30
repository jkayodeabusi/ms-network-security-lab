# T1·08 · Protecting Public Web Apps on Azure with Front Door WAF and DDoS Protection

**Solution report** · status: **run live on 2026-12-30, then torn down.**

| | |
|---|---|
| **Company** | an online shop, a composite, before its holiday sale |
| **Who asks** | the person who runs the shop, a week before the sale |
| **The problem** | bots guess passwords and copy prices, and the servers can be reached around the edge |
| **What must stay true** | one way in to each app, limits per caller, and a record of what was blocked |
| **Track and tags** | Track 1 · Block B · Network and app delivery · AZ-700 / SC-500 |

## 1. The business scenario

The shop has a global storefront, a partner portal and a public API. A bot swarm hits the sign-in page. The story puts it
at 30,000 requests a minute; the lab sends far fewer. Edge rules don't help if `*.azurewebsites.net` answers too.

## 2. The build, step by step

1. **Choose the load balancer.** HTTP for the world, Front Door. HTTP inside one region and network, Application Gateway.
2. **Front Door Premium with WAF.** Managed rules, bot manager, rate limits.
3. **A Private Link origin.** The shop has no public endpoint.
4. **Application Gateway WAF_v2** for the partner portal: TLS, header rewrites, Detection then Prevention.
5. **Access restrictions** as a second lock: our Front Door ID only.
6. **API Management:** check the token, limit each caller.
7. **DDoS Protection** on the public address we own.

## 3. Architecture

See [diagram.md](diagram.md) for the trust boundaries and `solution-report.html` for the interactive version.

## 4. Every service and its job

| Service | Its job | What it stops | The one setting |
|---|---|---|---|
| **Front Door Premium** | take every public request at the edge | direct traffic to the shop, with the private origin | the Private Link origin |
| **Front Door WAF** | inspect and limit | injection, scripted clients, sign-in floods | Prevention mode |
| **Private endpoint** | carry traffic to the app privately | a public endpoint | public network access: Disabled |
| **Access restrictions** | the second lock | strangers, if public access returns | the X-Azure-FDID header rule |
| **Application Gateway WAF_v2** | front the partner portal | injection at the portal | WAF mode: Prevention |
| **API Management** | decide who may call, how often | calls without a token; one caller flooding | `rate-limit-by-key` |
| **DDoS IP Protection** | guard one public address | network floods | protection on the gateway IP |
| **Log Analytics** | keep what the WAFs did | "blocked" claims with no proof | diagnostic settings |

## 5. What the live run showed

17 PASS, 0 FAIL. Rate limits let extra requests through: 221 of 300 in the first run, with a limit of 100 a minute.
The API limit of 20 a minute let 28 calls through. Turning off both locks on the shop let all 300 sign-ins reach the app.
Output: [evidence/live](../evidence/live/).

## 6. What it does not show

A botnet, a slow bot with a real browser's user agent, the HTTP DDoS ruleset (it needs past traffic), DDoS mitigation
under a real flood, or a gateway log of a Prevention-mode block (the block itself returned HTTP 403).

## 7. Cost

About USD 1.30 an hour with every extra on. See the table in the [README](../README.md).
