# T1·08 click-through: Front Door WAF, a private origin and a locked-down app

The lab ran live on 2026-12-30. The screenshots are from that run, with account details, IDs and addresses blurred.
They show the finished settings as built by the Bicep code, not each click of building them by hand, so menu names in
the numbered steps may differ a little in your portal. `scripts/verify.ps1` reads the settings back.

## Step 1 · Pick the load balancer (decision only)

| Question | Answer | Service |
|---|---|---|
| Web traffic, users in many countries, needs edge WAF? | yes | **Azure Front Door** (the shop and API) |
| Web traffic, one region, inside your own network layout? | yes | **Application Gateway** (the partner portal) |
| Not HTTP (TCP or UDP), one region? | yes | Load Balancer |
| Only DNS-based choice between endpoints? | yes | Traffic Manager |
| Traffic must pass through a third-party firewall appliance? | yes | Gateway Load Balancer |

## Step 2 · Front Door Premium with WAF  (`bicep/modules/frontdoor.bicep`, `waf-frontdoor.bicep`)
1. Search **Front Door and CDN profiles** → **Create** → Azure Front Door, custom create, tier **Premium**.
2. Search **Web Application Firewall policies** → **Create** → policy for **Global WAF (Front Door)**, tier Premium,
   mode **Prevention**.
3. **Managed rules**: Default rule set 2.1 and Bot Manager 1.1. In Bot Manager → UnknownBots, set **Bot300200** and
   **Bot300300** to **Block** (web pages only, never on the API's policy).
4. **Custom rules**: rate limit `LimitSignIns` (RequestUri contains `/login`, 100 per 1 minute, Block) and
   `LimitEveryone` (1500 per 5 minutes). Optional geo rule: block when the country is NOT in your list, and keep `ZZ`.
5. Associate the policy with the Front Door endpoint.

![Front Door profile on the Premium tier](img/01-front-door-overview.png)

![The web WAF policy, in Prevention mode](img/02-waf-policy.png)

![Default rule set 2.1 and Bot Manager 1.1](img/03-managed-rules.png)

![The two rate limit rules](img/04-rate-limit-rules.png)

## Step 3 · Private Link origin
1. The Front Door profile → **Origin groups** → your group → the App Service origin → turn **Private Link** on,
   target sub-resource **sites**.
2. The web app → **Networking** → **Private endpoint connections** → **Approve** the pending request.
3. The web app → **Networking** → **Public network access**: **Disabled**.

![One origin group for the shop and one for the API](img/05-origin-groups.png)

![The private endpoint request from Front Door, approved](img/07-private-endpoint.png)

![The shop's networking page: public access disabled, one private endpoint](img/06-shop-networking.png)

![Public network access set to Disabled](img/08-public-access-off.png)

## Step 4 · Application Gateway WAF_v2 for the partner portal  (`portal-gateway.bicep`, `EnablePortal`)
1. Search **Application gateways** → **Create**, tier **WAF V2**, a new VNet and public IP.
2. Listener **HTTPS 443** with a certificate; backend = the portal web app, HTTPS, host name from backend.
3. **Rewrites**: add `Strict-Transport-Security` and `X-Content-Type-Options`; remove `Server`.
4. WAF policy: start in **Detection**. Read the firewall log, then switch to **Prevention** (`deploy.ps1 -Enforce`).
5. The portal web app → **Networking** → **Access restrictions**: allow only the gateway's public IP.

![The header rewrite set on the gateway](img/10-gateway-rewrites.png)

![The gateway WAF policy after the switch to Prevention](img/11-gateway-waf.png)

## Step 5 · The second lock  (`web-app.bicep`)
1. The shop web app → **Networking** → **Public network access** (this opens **Access restrictions**).
2. Add a rule: type **Service Tag** `AzureFrontDoor.Backend`, HTTP header `X-Azure-FDID` = your **Front Door ID**
   (the profile's **Overview** page).
3. **Unmatched rule action: Deny.**

![The rule that stays behind: Front Door's service tag allowed, everything else denied](img/09-access-rules.png)

In this picture "select virtual networks" is ticked only to show the rule list. It was not saved, and public access
stayed disabled.

These rules are not checked for traffic that arrives over the private endpoint. They matter the day someone turns
public access back on.

## Step 6 · API Management  (`api-management.bicep`, `api-policy.xml`, `EnableApi`)
1. Create an API Management service (**Basic v2**), then an API `catalogue` with `GET /prices`.
2. **Inbound policy**: `check-header` for the Front Door ID, `validate-jwt`, then `rate-limit-by-key` on the token
   subject. The lab signs its own test tokens; in production validate Microsoft Entra tokens.
3. Put it behind its own Front Door endpoint with its own WAF policy.

![The catalogue API and its inbound policies](img/13-api-policy.png)

## Step 7 · DDoS Protection (a decision, then a flag)
- Front Door's edge already has platform DDoS protection. There is no public IP of yours to enable it on.
- The gateway has your own public IP. **DDoS IP Protection** covers one address (`EnableDdosIp`).
  **DDoS Network Protection** covers up to 100 addresses for one monthly fee; this lab doesn't deploy it.

![The gateway's public IP with DDoS IP Protection](img/12-ddos-protection.png)
