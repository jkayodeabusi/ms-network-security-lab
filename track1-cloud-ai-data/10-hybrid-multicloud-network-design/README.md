# T1·10 · Designing Azure Hybrid and Multicloud Network Security with SSE

An architecture checkpoint. There is nothing to deploy here, and nothing on this page was deployed or tested.

**Scenario:** a manufacturer adds a second Azure region and buys a company that runs on AWS.

| Choice | Options | Recommended here | Pick the other when |
|---|---|---|---|
| Layout | Hub-and-spoke with Virtual Network Manager, or Virtual WAN | Hub-and-spoke | About 30 or more branches, or many regions |
| Firewall | Azure Firewall, or a partner appliance | Azure Firewall Premium | One vendor's policy must cover both clouds |
| AWS link | Site-to-site VPN, or ExpressRoute with Direct Connect | VPN with BGP, after the address check | You need steady bandwidth or a private path |
| Admin access | Private Access, point-to-site VPN, Bastion | Private Access, with Bastion for consoles | Someone needs the whole network (VPN) |
| Web firewall | Front Door, or Application Gateway | Front Door Premium, origin locked | One region, or rules per region |
| Internet egress | Entra Internet Access, or office firewall only | Internet Access for people, Azure Firewall for servers | Your licences don't include it |

**Check this first:** if the two companies' address ranges overlap, gateway NAT does not work with BGP on 169.254 (APIPA) addresses, which is how the standard Azure to AWS BGP setup is built. Renumber, use static routes with NAT (test it first), or publish only the needed apps through Private Access.

**Licences and cost, if you build it:** Entra Internet Access and Private Access are licensed separately (or through Entra Suite). Azure Firewall, VPN Gateway, Front Door, Bastion and ExpressRoute bill while they exist.

**Architecture pack:** open [architecture/solution-report.html](architecture/solution-report.html) in a browser.

**Builds it draws on:** the block's hands-on episodes on hub-and-spoke networking, factory connectivity, web protection and private PaaS access. Those labs are not published yet.

## Exam-style questions

1. Factory offices connect as remote networks and staff there can't open a private app. **Answer:** Private Access isn't supported over remote networks; the device needs the client.
2. Ranges overlap, the AWS link runs BGP on APIPA addresses, and someone proposes gateway NAT. **Answer:** not as it stands.
3. The origin allows only the `AzureFrontDoor.Backend` service tag. **Answer:** not locked to your Front Door; check `X-Azure-FDID` or use Private Link.

## Sources

Checked on Microsoft Learn on 2026-12-30. The recommendations are our own judgement.

- https://learn.microsoft.com/credentials/certifications/resources/study-guides/sc-100
- https://learn.microsoft.com/credentials/certifications/resources/study-guides/az-700
- https://learn.microsoft.com/azure/networking/design-guide/virtual-wan
- https://learn.microsoft.com/azure/networking/design-guide/azure-virtual-network-manager
- https://learn.microsoft.com/azure/firewall/features-by-sku
- https://learn.microsoft.com/azure/networking/security/zero-trust-azure-firewall
- https://learn.microsoft.com/azure/architecture/networking/architecture/hub-spoke-virtual-wan-architecture
- https://learn.microsoft.com/azure/vpn-gateway/vpn-gateway-howto-aws-bgp
- https://learn.microsoft.com/azure/storage-mover/cloud-to-cloud-private-network-configuration
- https://learn.microsoft.com/azure/vpn-gateway/nat-overview
- https://learn.microsoft.com/azure/networking/design-guide/developer-admin-access
- https://learn.microsoft.com/azure/bastion/bastion-faq
- https://learn.microsoft.com/entra/global-secure-access/concept-connectors
- https://learn.microsoft.com/entra/global-secure-access/how-to-configure-connectors
- https://learn.microsoft.com/azure/networking/design-guide/web-application-firewall
- https://learn.microsoft.com/azure/frontdoor/origin-security
- https://learn.microsoft.com/entra/global-secure-access/concept-internet-access
- https://learn.microsoft.com/entra/global-secure-access/concept-shadow-ai-discovery
- https://learn.microsoft.com/entra/global-secure-access/concept-transport-layer-security
- https://learn.microsoft.com/entra/global-secure-access/concept-remote-network-connectivity
- https://learn.microsoft.com/entra/global-secure-access/overview-what-is-global-secure-access

