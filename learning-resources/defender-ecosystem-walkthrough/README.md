# Defender ecosystem walkthrough

## Purpose
Show practitioners that Microsoft Defender is six products across two portals, and that useful signals for a SIEM come from all of them. Cloud engineers tend to know Defender for Cloud and miss the others. Microsoft 365 admins tend to know the reverse.

## What is inside
| File | What it is |
|---|---|
| [Defender-Ecosystem-Deck.pptx](Defender-Ecosystem-Deck.pptx) | 12-slide deck, light design with one red accent |
| [video-script.md](video-script.md) | Script for the SecureTechWithJKA video, with title, description and tags |

The two portals:
- security.microsoft.com: Defender for Endpoint, Cloud Apps, Office 365 and Identity
- portal.azure.com: Defender for Cloud and Defender for IoT

## Result
The deck and script are finished and written for a LinkedIn carousel and a YouTube walkthrough. The script's Defender for Servers section was checked against Microsoft Learn: Plan 1 is the Defender for Endpoint integration, and Plan 2 adds agentless scanning, just-in-time VM access, file integrity monitoring and compliance assessment.

## Lessons learned
- Building a Sentinel SIEM project showed that the signals needed for visibility and response do not come only from Defender for Cloud. Identity, endpoint, email and SaaS sources matter just as much.
- Plan names are easy to get wrong. Check feature-to-plan mapping on Microsoft Learn before publishing.
- A dark, dense deck was hard to read. Moving to white, plenty of space and a single accent colour made the same content easier to follow.
