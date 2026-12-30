# T1·08 · Protecting Public Web Apps on Azure with Front Door WAF and DDoS Protection

A retailer has a storefront, a partner portal and a public API, and a holiday sale coming. Bots are guessing passwords
and copying prices. The web firewall at the edge doesn't help if the servers can still be reached directly.

**Status: run live in Azure (Sweden Central) on 2026-12-30.** The final check read 17 PASS, 0 FAIL, and the lab was torn down the same day.

- [Click-through guide](guide/click-through.md), with screenshots from the run
- [Break it](break-it.md)
- [Architecture](architecture/diagram.md), [solution report](architecture/solution-report.md) (interactive: `architecture/solution-report.html`), [decision record](architecture/adr-001-private-origin-and-two-front-doors.md), [threat notes](architecture/threat-notes.md)
- [Live run output](evidence/live/) and [offline test output](evidence/offline-checks.txt)

## What the live run showed

| Test | Result |
|---|---|
| 300 sign-in attempts through Front Door, limit 100 a minute, four runs | 79, 178, 300 and 140 of them got HTTP 429; the rest reached the app (401) |
| 40 API calls with one token, limit 20 a minute | 28 answered, 12 got HTTP 429 |
| 300 attempts straight at the shop, all locks on | all HTTP 403 |
| Public endpoint turned back on | still all 403; verify 16 PASS, 1 FAIL |
| Second lock turned off as well | all 401, so every attempt reached the app; verify 13 PASS, 4 FAIL |
| Locks restored | all 403; verify 17 PASS, 0 FAIL |
| SQL injection probe at the gateway, Detection then Prevention | HTTP 200, then HTTP 403 |

The rate limits are not exact. In the first run 221 requests got through a limit of 100, because Front Door counts per
edge server.

One bug only the live run found: the app's start-up command had single quotes, which App Service also uses to wrap it,
so the app exited at start. The code now passes the script in an app setting (`SERVER_JS`).

## What each part does

| Step | Part | Its job | What it hands on |
|---|---|---|---|
| 2 | Front Door Premium + WAF | stops injection, scripted clients and sign-in floods at the edge | clean requests, and its Front Door ID |
| 3 | Private Link origin | the shop has no public endpoint | a private path only Front Door uses |
| 4 | Application Gateway WAF_v2 | the partner portal: TLS, header rewrites, detect then prevent | requests from one known IP |
| 5 | App Service access restrictions | second lock: only our Front Door | refusal if public access returns |
| 6 | API Management | checks the token, limits each caller | per-caller counts |
| 7 | DDoS Protection | network floods against your own public IPs | a decision, and one optional flag |

## COST

List prices in US dollars, East US, from the Azure retail price API on 2026-12-30. Check your region.

| Item | Price | Default |
|---|---|---|
| Front Door Premium base fee | $330 a month, billed by the hour (about $0.45 an hour), plus requests | on |
| App Service B1 (Linux) | about $0.02 an hour | on |
| Application Gateway WAF_v2 | $0.36 an hour, plus capacity units | off: `EnablePortal` |
| API Management Basic v2 | about $0.21 an hour | off: `EnableApi` |
| DDoS IP Protection | about $0.27 an hour per IP | off: `EnableDdosIp` |
| DDoS Network Protection | about $2,900 a month | **not deployed by this lab** |

Everything on for one afternoon is a few dollars. Left running it is several hundred a month, so **tear down the same day**.

## Run it

From `scripts/`, after putting `SubscriptionId` in `config.local.psd1`:

```powershell
.\deploy.ps1 -WhatIf
```

```powershell
.\deploy.ps1
```

```powershell
.\verify.ps1
```

```powershell
.\attack.ps1
```

```powershell
.\teardown.ps1
```

## What this lab does not show

- The traffic comes from one computer. It proves the rate limit and the origin lock-down, not defence against thousands
  of addresses.
- Rate limits are counted per edge location, and low thresholds let some extra requests through.
- A bot with a real browser's user agent and a slow pace can get past bot rules and IP limits.
- The portal uses a self-signed certificate, and the API uses lab-signed tokens.
