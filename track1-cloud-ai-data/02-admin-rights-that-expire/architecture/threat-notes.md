# T1·02: threat notes

A short STRIDE pass on privileged access, plus the AI-specific points.

| Threat | Example at Kestrel Pay | Control in this lab | Left for later |
|---|---|---|---|
| **Spoofing:** stolen admin session | a token for one of the fourteen GAs is replayed at 3 a.m. | no standing GA; activation needs approval and a fresh phishing-resistant sign-in (c1) | token protection; CAE strict location (T1·01) |
| **Tampering:** CA switched off | the attacker edits or deletes the CA policy that protects admins | protected actions: CA changes need context c2 | — |
| **Tampering:** production deleted | one command removes `rg-t102-prod` | CanNotDelete lock; Owner itself behind PIM | Azure Policy deny assignments (later episodes) |
| **Repudiation** | "I never activated Global Admin" | PIM activation history: reason, approver, start and end time | Sentinel workbook for PIM activations (later episodes) |
| **Information disclosure** | the help desk reads or resets an executive's account | Dublin AU scope; restricted management AU for executives | — |
| **Denial of service:** locked out | PIM or CA misconfigured and nobody can activate | two break-glass accounts, excluded from CA; break-glass checked before any change | yearly break-glass test |
| **Elevation of privilege:** leftover rights | the contractor keeps Owner after the contract | eligibility expires 2027-03-31; App Operator role for daily work; access reviews | — |
| **Elevation of privilege:** Privileged Role Admin | someone grants themselves GA through PRA | PRA is also eligible-only, behind approval | — |

## AI-specific
- **Defender CSPM (CIEM)** uses activity data to flag permissions that aren't used. It's a recommendation, and a person decides.
- The **CA optimization agent** (Security Copilot) proposes new policies in report-only and changes existing ones only when an admin approves. Treat its suggestions like a pull request.
- An **AI agent's own identity** (a service principal or managed identity) also needs least privilege. That's covered in the Copilot and agent security episodes.
