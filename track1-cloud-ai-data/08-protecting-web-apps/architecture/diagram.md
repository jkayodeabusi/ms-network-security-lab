# T1·08 · Protecting Public Web Apps on Azure with Front Door WAF and DDoS Protection: architecture

**Interactive version:** `architecture/solution-report.html` in this folder. Pick a path or a phase, or play the story.

> Status: run live on 2026-12-30, then torn down.

```mermaid
flowchart LR
  shopper["Shoppers"]
  bots["Bot swarm"]
  partner["Partners"]
  subgraph EDGE["Microsoft global edge"]
    afd["② Front Door Premium"]
    waf["② WAF<br/>managed rules · bot manager<br/>rate limits"]
  end
  subgraph SUB["Test subscription · rg-t108-webshop"]
    pe["③ Private endpoint<br/>created by Front Door"]
    shop["③ ⑤ Shop on App Service<br/>public access off"]
    apim["⑥ API Management<br/>token + limit per caller"]
    ddos["⑦ DDoS IP Protection"]
    gw["④ Application Gateway WAF_v2"]
    portal["④ Partner portal<br/>one allowed address"]
    law["Log Analytics"]
  end
  shopper --> afd
  bots --> afd
  afd --> waf
  waf -- "shop" --> pe --> shop
  waf -- "API, with Front Door ID" --> apim
  bots -. "✗ 403 around the edge" .-> shop
  partner --> gw --> portal
  ddos -. "protects the public IP" .-> gw
  waf --> law
  gw --> law
```

## Trust boundaries
1. **Internet → edge.** Every request is untrusted, including one with a browser's user agent.
2. **Edge → shop.** A private endpoint that Front Door asks for and the app's owner approves. There is no public endpoint.
3. **Edge → API.** API Management is public, so it checks the Front Door ID, then the token.
4. **Internet → gateway.** The portal has its own public address. That address is what DDoS Protection covers.
5. **Gateway → portal.** The app accepts the gateway's address and nothing else.

## Data plane and control plane
- **Data plane:** sign-ins, price requests and portal pages.
- **Control plane:** WAF policies, origins, access restrictions, API policy (Bicep), and the private endpoint approval (script).
