# T1·07: threat notes

A short STRIDE pass on connecting a factory.

| Threat | Example at Aldergate | Control in this lab | Left for later |
|---|---|---|---|
| **Spoofing:** a stolen VPN password | an attacker signs in as an engineer | Private Access with Conditional Access (not run live) | phishing-resistant sign-in (T1·01) |
| **Spoofing:** another device builds the tunnel | the pre-shared key leaks | random key, passed as a secure parameter | certificate authentication; keep the key in Key Vault |
| **Tampering:** images changed on the way | someone on the path | IPsec with GCMAES256 | — |
| **Repudiation** | "the line never sent that" | the line signs in as itself | storage resource logs |
| **Information disclosure:** images read in public | a shared key or public access left on | keys off, public network access Disabled | Defender for Storage (T1·12) |
| **Denial of service:** maintenance or a dead tunnel | instance restart during a shift | two tunnels and BGP | a second device at the plant; zone and region plan |
| **Elevation of privilege:** moving across the network | from one laptop to every server | one app segment, one port (not run live) | NSGs and a firewall at both ends (T1·06) |

## AI-specific
- **[AI workload] The images are training data.** Whoever can write to the store can shape what the model learns. The line's
  identity can write, so a compromised line computer can poison the set. Review and version the data before training.
- **The model isn't built here.** This lab stops at getting images in safely.
