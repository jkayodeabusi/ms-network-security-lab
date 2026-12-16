# ADR-001: Authentication strength "Phishing-resistant MFA" instead of "Require MFA"

**Status:** accepted · **Episode:** T1·01 · **Date:** 2026-12-16

## Context
Harbourline already required MFA. Both incidents went through it: a push approval given at 02:07 after 40 prompts, and a password reset talked out of the help desk. The CISO's requirement: *no factor a person can be talked out of may unlock an account.*

## Options
| | A. Require MFA + number matching | B. Authentication strength: Phishing-resistant MFA (chosen) |
|---|---|---|
| Methods that satisfy it | push (with number), SMS, voice, OATH codes, passkeys | passkeys (FIDO2), Windows Hello for Business, certificate-based auth |
| Push bombing | slowed down: the user must type a number, but can still be talked into it | no prompt to approve |
| Adversary-in-the-middle page | relays the code or the approval in real time | the browser releases the passkey only to the real site |
| Help-desk social engineering | an SMS or voice code can be read out | no code to read out; recovery goes through a TAP after Face Check |
| Rollout cost | none: users already have it | every user registers a passkey; a TAP bootstraps it |

## Decision
**B.** Option A makes approving harder but still leaves the decision with a tired person at 02:07. B moves the check into the protocol: the credential only works on the real site. The authentication strength is set in Conditional Access as the grant, in report-only first, scoped to the claims pilot plus admins.

## Consequences
- Every pilot user needs a passkey before `-Enforce`. The one-time TAP (max 8 h) is how they get one without a password.
- Devices and browsers without passkey support can't sign in once enforced. Report-only results in the sign-in logs show who would be blocked.
- SMS and voice are removed for the pilot, so a lost passkey means a help-desk TAP. That's why the Face Check step matters.
- Break-glass accounts are excluded from every policy and are the way back in if something goes wrong.
