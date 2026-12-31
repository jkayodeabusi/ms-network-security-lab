# Designing a Ransomware-Resilient Zero Trust Reference Architecture on Microsoft

T1·28, the Track 1 capstone. **This is a design. There is no lab here: nothing was deployed, run or tested.** Ambervale Harvest is a made-up company. Facts were checked against Microsoft Learn on 31 December 2026.

Open [architecture/solution-report.html](architecture/solution-report.html) for the clickable diagram.

## The problem

Ambervale insures farms. AI agents read satellite pictures, price each claim and prepare the payment. It's harvest week, the claims system is encrypted, and a note gives three days.

## Three designs

| | Design | Verdict |
|---|---|---|
| A | Buy the full security suite and switch everything on | Rejected: products without a priority order |
| B | Prevent harder: stronger sign-in, web firewall, faster patching | Rejected as the whole plan: nothing to fall back on when one gap is missed. Its work is step 7 below |
| C | Assume breach: recover first, then limit the damage, then prevent | **Chosen** |

## The design, in priority order

| # | Question | What the design does | Episodes |
|---|---|---|---|
| 1 | What must keep running? | The business writes the minimum viable company: take a claim, check it, pay it | this one |
| 2 | Is there a copy they can't touch? | Backup vault with always-on soft delete, immutability and multi-user authorisation; Entra Backup and Recovery; permanent deletion as a protected action; infrastructure rebuilt from code | 13, 20 |
| 3 | Who holds the keys? | Passkeys, just-in-time admin, two emergency access accounts, managed and agent identities | 01 to 05 |
| 4 | How far can one key go? | Policy guardrails, segmentation, private endpoints, web firewall, workload baselines | 06 to 11, 13 to 16 |
| 5 | What can be stolen? | Labels, DLP, insider risk, oversharing fixes, database controls, email protection | 12, 17 to 23 |
| 6 | Who sees it? | Exposure management, Defender XDR, Sentinel, attack disruption, playbooks, a response team that has practised | 24 to 27 |
| 7 | How do they get in? | Phishing-resistant sign-in for everyone, patching by default, a secure pipeline | 01, Track 2 |
| 8 | What can the agents do? | Least privilege, a person approves large or new payments, every action logged, a way to pause | 04, 15 |

## Which framework answers which question

| Question | Framework |
|---|---|
| What could the whole estate look like? | Microsoft Cybersecurity Reference Architectures (MCRA) |
| Which controls should be on? | Microsoft cloud security benchmark (MCSB). v2, with the AI domain, is in preview |
| What principles judge a choice? | Zero Trust: verify explicitly, least privilege, assume breach |
| How do we roll it out? | Cloud Adoption Framework, with Azure landing zones |
| Is this workload well built? | Azure Well-Architected Framework, security pillar |

The SC-100 outline says "Zero Trust adoption framework". Microsoft Learn now organises adoption under the Security Adoption Framework.

## Decide before you build

- **Locking immutability can't be undone.** Try it unlocked first.
- **Who holds the second approval.** It must be someone who doesn't run the vault.
- **Directory recovery has limits.** Up to 7 days on the standard plan, and nothing that was permanently deleted.
- **A restore time nobody has measured is a guess.** Restore a whole system, identity included, and date it.

## Licences and cost

Nothing to run, so nothing to pay. Building it would need Entra ID P2, Microsoft 365 E5 or equivalent add-ons, billed Defender for Cloud plans, Sentinel ingestion, backup storage, and an incident response retainer.

## Not done

- Nothing here has been built or tested.
- The design reuses what the other episodes build. It hasn't been re-read against their live results and several aren't finished.
- Preview features are marked as preview. They aren't exam answers.
