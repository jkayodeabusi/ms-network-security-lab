# ADR-001: Two tunnels for the plant, one app for the people

**Status:** accepted · **Episode:** T1·07 · **Date:** 2026-12-30

## Context
The line uploads all the time, and a gateway instance can restart at any hour inside a maintenance window. Engineers
need one dashboard at the plant, and today they get the whole network.

## Decision 1: how does the plant connect?
| | A. One tunnel, typed routes | B. Two tunnels with BGP (chosen) | C. ExpressRoute |
|---|---|---|---|
| Reboot of one instance, our run | 1 upload lost, 18 s gap | 0 lost | not tested |
| Routes | typed by hand | learned | learned |
| Goes over the internet | yes, encrypted | yes, encrypted | no |
| What it needs | one local network gateway | two, plus BGP | a connectivity provider |

**B** for the three plants now. **C** is the design for the main plant if images must stay off the internet.

## Decision 2: how do engineers get in?
| | A. Keep the client VPN | B. Point-to-site VPN with Entra sign-in | C. Entra Private Access (chosen) |
|---|---|---|---|
| Sign-in | old password | Entra, so MFA and Conditional Access | Entra, so MFA and Conditional Access |
| What they reach | the network | the network the gateway routes to | the app segments you publish |
| Extra licence | — | no | Private Access or Entra Suite |

**C**, because the reach is the problem. **B** is the answer when there is no budget for C, with NSGs to narrow it.

## Consequences
- Two tunnels mean two connections to watch, and a BGP setup on the plant device.
- "Connected" isn't enough as a health check. Check that uploads arrive.
- Private Access needs a connector on a Windows server at the plant, and that server needs patching.
- The Private Access part of this design has not been run live.
