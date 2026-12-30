# T1·18 · Preventing Data Leaks with Microsoft Purview DLP Across Microsoft 365 and Endpoints

**Solution report** · status: **partly run live on 2026-12-30, in simulation. Nothing was blocked.**

| | |
|---|---|
| **Company** | Brackenfold Pharma, a drug maker (fictional) |
| **Who asks** | The head of research, after somebody pasted a formulation into a public AI chatbot |
| **The problem** | people have to share with partners, and the formulations go out with everything else |
| **What must stay true** | the formulation stays in, the work goes on, and there's a safe way to say yes |
| **Track and tags** | Track 1 · data security · SC-401 / AB-650 |

---

## 1. The business scenario

A researcher wants to know why a coating cracked. They copy a paragraph, open a public AI chatbot and paste. The paragraph has a
formulation code in it. No mail was sent and no file was shared, so none of the usual checks saw anything.

## 2. Closing the ways out, step by step

1. **What are we protecting?** A **sensitive information type** knows what a formulation code looks like.
2. **Mail, files and chat.** One **DLP policy** covers Exchange, SharePoint, OneDrive and Teams.
3. **How strict?** One code: say why. Five or more: no.
4. **The laptop.** **Endpoint DLP** covers the paste, the upload, USB and print. **Just-in-time protection** holds files nobody has checked.
5. **The old rules.** File policies in **Defender for Cloud Apps** are being retired, so they move to Purview.
6. **A safe way to say yes.** **Message Encryption** sends partner mail encrypted, and closes it after seven days.
7. **Our own AI.** **DLP for Copilot** gives no answer to a prompt with a formulation in it.

## 3. Architecture

See [diagram.md](diagram.md) for the Mermaid version with trust boundaries. The interactive version is `solution-report.html`.

**Read it as three questions.** What are we looking for? Where can it leave? What should people do instead?

## 4. Every service and its job

| Service | Its job at Brackenfold | What it stops | The one setting | Live status |
|---|---|---|---|---|
| **Sensitive information type** | know a formulation code | rules that each guess differently | the pattern `BKF-####-XX` | built |
| **DLP: mail, files and chat** | watch what's shared with outsiders | a formulation by mail or link | shared with people outside | in simulation |
| **Rule order and override** | match the answer to the size of the leak | people working around a flat "no" | override with a reason, for one code only | in simulation |
| **Endpoint DLP** | watch the laptop | the paste into an AI website | the website group **on the rule** | in simulation, no laptop yet |
| **Just-in-time protection** (portal) | hold a file until it's checked | the gap for new files | fallback: allow | not switched on |
| **Defender for Cloud Apps** (portal) | hand over its old file policies | rules that stop when they're retired | Migrate | not looked at; the move is paused |
| **Message Encryption** | send partner mail safely | "I had no other way to send it" | expiry: 7 days | not built, template refused |
| **DLP for Copilot** | same rule for our own AI | a formulation in a prompt | processing prompts: block | in simulation |

## 5. Build phases

| Phase | What gets built | Deliverable | Exhibits |
|---|---|---|---|
| 1 · Know it | the information type | one definition for every rule | A |
| 2 · Watch it | three policies, four rules, in simulation | matches, and nobody interrupted | B, C, D |
| 3 · Say yes safely | encrypted partner mail | a way out we want people to use | E |
| 4 · Switch it on | `-Enforce`, then the paste on a test laptop | the paste is stopped | F, G |

## 6. Exhibits

| | What was tested | Result |
|---|---|---|
| **A** | the pattern on the sample files | offline: 1 code in one, 6 in the other |
| **B** | the policies read back from the tenant | live, in simulation: 10 PASS, 2 FAIL, 3 WARN, 3 MANUAL |
| **C** | the AI website group on the devices rule | live: paste and upload read back as Block. Added in the portal, because PowerShell didn't list the group |
| **D** | device settings from a Global Administrator session | live: hidden. Visible after a role, a Purview Suite trial and a licence |
| **E** | the branded mail template | live: refused with a server side error. The 2 FAIL in B |
| **F** | break it: the policy left in simulation | offline only: exactly 1 FAIL, restored to 0 |
| **G** | a real paste on a test laptop | **not run yet** |

## 7. Decisions and limits
- [ADR-001](adr-001-tiered-blocks-and-one-pattern.md): one pattern, and a block that fits the size of the leak.
- [Threat notes](threat-notes.md): the ways out, and the ways the control itself fails.
- **Nothing has been enforced.** No test mail, file, paste or prompt has gone through the policies.
- **Blocking Copilot prompts** is marked preview on Microsoft's page (9 December 2026).
- **Cloud Apps file policies** for SharePoint and OneDrive retire on 6 January 2027, by Microsoft's page. On 30 December the Purview portal
  said the move was "temporarily unavailable" (MC1449180).
- **Licence:** Endpoint DLP is listed under Microsoft 365 E5 and the Purview Suite, not Office 365 E5.
