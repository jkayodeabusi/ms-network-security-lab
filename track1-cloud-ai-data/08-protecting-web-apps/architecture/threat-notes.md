# T1·08: threat notes

A short STRIDE pass on a public shop, portal and API.

| Threat | Example | Control in this lab | Left for later |
|---|---|---|---|
| **Spoofing:** stolen passwords tried one after another | 300 sign-ins at a time | rate limit on `/login`; scripted clients blocked | stronger sign-in for customers |
| **Spoofing:** a script that says it is a browser | changed user agent, slow pace | nothing here stops it reliably | behaviour signals in the app; the AI bot ruleset (preview) |
| **Tampering:** injection in a request | SQL injection probe | default rule set 2.1, Prevention at the edge and the gateway | code fixes in the app |
| **Repudiation** | "we never saw that attack" | WAF and firewall logs in Log Analytics | alerts (T1·27) |
| **Information disclosure:** price scraping | many calls with one token | `rate-limit-by-key` on the token subject | quotas per partner |
| **Denial of service:** request floods | a swarm at the sign-in page | rate limits at the edge | HTTP DDoS rules need past traffic to act |
| **Denial of service:** network floods | traffic at the gateway's public IP | DDoS IP Protection | Network Protection for many addresses |
| **Elevation of privilege:** around the edge | a request straight to `*.azurewebsites.net` | public access off; service tag and Front Door ID behind it | a policy that denies public access (T1·11) |

## AI-specific
- **[AI attack] A bot can rewrite its own headers and pace.** User agent rules catch the lazy ones. Limits keyed on the
  token catch a caller however it dresses, on the API. On the sign-in page the limit is per address.
- **One test machine.** The lab sends from one address, so it shows nothing about a swarm spread over thousands.
