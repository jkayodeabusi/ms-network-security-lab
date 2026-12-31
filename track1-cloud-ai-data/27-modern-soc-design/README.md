# Designing a Modern SOC with Microsoft Sentinel and Defender XDR

T1·27, an architecture checkpoint. **This is a design. There is no lab here: nothing was deployed for this episode.** Facts were checked against Microsoft Learn on 31 December 2026.

- [Clickable diagram](architecture/solution-report.html)
- [Detection coverage of the rules built so far](architecture/mitre-coverage.md)

## The problem

Fernleigh is a made-up hospital group with its own servers, Microsoft 365, Azure, a patient app in AWS and medical devices. Its security team of three is asked: if someone got in tonight, would we see it?

The design follows one attack: a stolen clinician account signs in from abroad, moves to a ward computer, copies patient files out and renames files. [The coverage page](architecture/mitre-coverage.md#one-attack-against-these-rules) shows which steps the rules built so far would see.

## Three designs

| | Design | Verdict |
|---|---|---|
| A | Put every log in Microsoft Sentinel and write a rule for each threat | Rejected. Copying raw product data costs money and repeats what Defender XDR already does. |
| B | Use Microsoft Defender XDR alone | Rejected. Firewall, AWS and application logs still need a SIEM, and hunting data is kept 30 days by default. |
| C | Defender XDR for its own signals, Sentinel for the rest, one incident queue in the Defender portal | **Chosen.** |

## Decisions

| Area | Decision | Trade-off |
|---|---|---|
| Workspaces | One primary; a secondary only for a real boundary | Secondaries don't get Defender XDR incidents |
| Correlation | Set it rule by rule and test | Merged incidents can give automation data it didn't expect |
| Logs | Rule-worthy events in the analytics tier, bulk in the data lake tier | No analytics rules on lake tables |
| Audit | Purview Audit, with the retention period agreed with legal | Ten years is a paid add-on and isn't retroactive |
| Hybrid and multicloud | Azure Arc and Azure Monitor Agent; AWS and GCP connectors; Defender for IoT for devices | More pieces to keep healthy |
| Response | Attack disruption, then playbooks, then a person for clinical devices | A person is slower |
| New rules | Choose analytics rule or custom detection per rule | Custom detections don't yet show on the MITRE page or drive Sentinel incident automation rules |

## Licences and cost

Nothing to run, so nothing to pay. Building it would mean Sentinel ingestion and retention charges, Defender licences, and Defender for IoT and Audit add-ons where used.

## Not done

- Nothing was built or tested for this design. Parts of it ran in T1·25 and T1·26.
- The MITRE ATT&CK page and the correlation setting were not viewed in a portal.
- Preview features (ISOC, the MITRE page, hunts) are marked as preview. They aren't exam answers.
