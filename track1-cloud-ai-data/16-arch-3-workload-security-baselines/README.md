# Designing Azure Workload Security Baselines with MCSB and Threat Modelling

T1·16, an architecture checkpoint. **This is a design. There is no lab here: nothing was deployed, run or tested.** Facts were checked against Microsoft Learn on 31 December 2026.

Open the [interactive report](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/16-arch-3-workload-security-baselines/architecture/solution-report.html) for the clickable diagram.

## The problem

Elmstead Bank (made up) is launching an AI lending platform. An applicant uploads payslips, an assistant drafts a recommendation, an underwriter decides. Account history stays on a server in the bank's building. What should it run on, what could go wrong, and how would the bank know its controls are on?

## Hosting options

| | Option | Verdict |
|---|---|---|
| A | Virtual machines | Rejected for this team. The operating system is yours to patch and harden. |
| B | Azure Container Apps and platform services | **Chosen** for a lending team with no platform team. |
| C | AKS | A good choice with a strong platform team. A cluster brings node images, admission rules and network policy to own. |

This verdict is a design opinion.

## Threat model: six boundaries, six STRIDE letters

| Boundary | Threat | Control | How you'd test it |
|---|---|---|---|
| Front door | Denial of service, including token spend | WAF (prevention) in front of a private API Management; token limit per caller | Send a burst and expect 429 |
| Payslip | Tampering, including hidden instructions | Holding area and malware scan; document guardrail | Upload a harmless test file and a planted instruction |
| App | Spoofing | Managed identity; keys disabled on the model, SQL and storage | Try a key and expect refusal |
| Model and data | Information disclosure | Every tool takes the applicant from the sign-in | Ask for another applicant's record and expect 403 |
| Old server | Repudiation, and settings nobody checks | Azure Arc, Azure Policy, Defender for Cloud; a decision log with the underwriter's name | Trace one decision back to a person |
| Decision | Elevation of privilege | The model's path can't write a decision; a person does | Try to approve as the app's identity |

## Baseline format

One row per control: the control, the Azure Policy that measures it, the effect (audit, then deny), the owner, and a date for any exception. Use the MCSB v1 service baselines, and the MCSB v2 (preview) AI controls as a checklist. Test each deny rule. In the T1·11 lab the built-in approved-models policy did not refuse command line deployments in our test, and a custom rule did.

## Known gaps

- Arc doesn't move or patch the server by itself or make the network private. Just-in-time access doesn't cover Arc machines.
- Human approval can't be checked by Azure Policy. Someone has to review how underwriters actually approve.
- Defender for AI Services raises alerts. It doesn't block on its own.

## Licences and cost

Nothing to run, so nothing to pay. Building it would bill for Application Gateway with WAF, API Management, Container Apps, the model, Azure SQL and any Defender for Cloud plans.

## Reuses

T1·11 (policy), T1·12 (storage, SQL, keys), T1·13 (virtual machines), T1·14 (containers), T1·15 (the AI app).
