# T2·16: threat notes

## Three bad days for this strategy

| | What happens | What the design does | What's still open |
|---|---|---|---|
| **1. An urgent fix at 16:52** | the leak alarm is broken and people are waiting | the emergency lane: secrets, packages, a second person and proof of the build; the rest within 24 hours | a problem we see a day late |
| **2. The scanner says nothing** | a tool is switched off or breaks, and the board is green | the code scanning rule also stops a pull request when the tool **isn't set up** or hasn't finished. Coverage is one of the five numbers | a scanner that runs, and is simply wrong. Scanners miss things |
| **3. A team that games the numbers** | they close findings as "won't fix" to look good | dismissals need a second person; exceptions end; we count how many come back | a friendly second person |

## STRIDE

| Threat | Example at Tarnbeck | Record |
|---|---|---|
| Spoofing | "the security team said it's fine" | 004 |
| Tampering | a comment in the code that silences a rule | 004 |
| Repudiation | nobody knows who switched the gate off | 005 |
| Information disclosure | a storage key in a public repo | 001, 002 |
| Denial of service | 3,450 stops a month: the gate itself is the outage | 002, 003 |
| Elevation of privilege | an administrator's full bypass | 005 |

## AI-specific
- **[AI defender]** Copilot Autofix proposes a fix next to the finding. A person still decides.
- **[AI workload]** Agents open more pull requests than people do. The same four questions apply to them, so the number of false stops matters more, not less.
- **[AI workload]** An agent may ask for an exception. It may not approve one, and it may not dismiss a finding.
