# How to implement Phishing-Resistant Sign-In with Microsoft Entra Passkeys and Conditional Access

**The story in plain English**

This project uses Microsoft Entra ID to stop phishing and social engineering from taking over employee accounts. The company is Harbourline Mutual, a fictional insurer with 2,000 employees.

The central idea is:

> Don't just make employees better at spotting phishing. Design the sign-in so that even if an employee is tricked, an attacker can't easily use that mistake to get in.

## 1. The business problem: two security incidents

Harbourline already has MFA (multi-factor authentication). Two attacks succeed anyway.

**Incident 1: MFA fatigue.** At 2:07 in the morning, an attacker tries to sign in as a claims agent. The agent's phone shows 40 MFA prompts. Half asleep, the agent approves one to make them stop. The attacker is in. This is also called push bombing.

**Incident 2: a cloned voice.** A week later, the help desk gets a call from a branch manager who is locked out and needs a password reset. It sounds like the manager, so the help desk resets the password. But the caller is an attacker, using AI to copy the manager's voice.

Nobody broke the MFA in either case. The attacker asked a person for access, and the person gave it. So the CISO wants to remove anything an employee can approve, read out or be talked into giving away.

## 2. The solution: five layers of protection

**1. Passkeys (FIDO2): nothing to approve, nothing to steal**
Employees sign in with a passkey instead of approving a prompt. The passkey only works on the real Microsoft sign-in site, so a fake page gets nothing it can use. SMS and voice codes are switched off, because a caller can talk someone into reading them out.

**2. Temporary Access Pass (TAP): a safe way to start or recover**
A new employee, or one who lost their passkey, needs a way in. IT gives them a temporary pass. It works once, lasts one hour by default and never more than eight. They use it to register a new passkey, so there's no new password to steal.

**3. Intune: is the laptop healthy?**
The right person on an unsafe laptop is still a risk. Intune checks four things: BitLocker (the disk is encrypted), Secure Boot (the laptop starts with trusted software), code integrity (Windows checks that its system files haven't been changed) and a minimum Windows version.

**4. Conditional Access: who gets in?**
This is where the decision is made. Five policies check every sign-in they cover:

| Policy | What it does |
|---|---|
| Old sign-in methods | Blocks old mail apps that can't do MFA |
| Phishing-resistant MFA | Accepts a passkey, but not a push prompt or a code |
| Healthy device | On Windows, claims staff need a laptop that passed the Intune checks |
| Risky sign-in | If a sign-in looks unusual, asks for the passkey again |
| Risky user | If the account itself looks stolen, forces a secure password change |

Microsoft Entra ID Protection uses machine learning to score the risk for the last two.

**5. Verified ID Face Check: a face, not a voice**
Before the help desk gives anyone a temporary pass, the caller takes a live selfie. It's compared with the photo in their verified employee ID. A copied voice is no longer enough.

## 3. How it works together

**A normal day**

1. The employee signs in with a passkey.
2. Entra ID confirms the passkey is real.
3. Intune has already reported whether the laptop is healthy.
4. Conditional Access looks at the passkey, the laptop and the risk.
5. If everything is fine, they're in. If not, they're blocked or asked for more proof.

**A lost passkey**

1. The employee calls the help desk.
2. They pass Face Check.
3. They get a one-time pass and register a new passkey.

**A stolen session**

What if an attacker steals a session after a good sign-in? They don't need the passkey any more. This is where Continuous Access Evaluation (CAE) comes in. Exchange and SharePoint check where the session is being used. Outside the office network, they reject it.

## 4. What was really built and tested?

I built this in a development tenant on 16 December 2026, using Graph Bicep and PowerShell. A script read the settings back, and every automated check passed. I saved the evidence, then took the lab down.

| Area | What really happened |
|---|---|
| Passkeys and Temporary Access Pass | Set up and checked. No employee signed in with a passkey |
| SMS and voice codes | Already off in this tenant |
| Intune device rules | Created and assigned to the pilot group |
| Five Conditional Access policies | Created in report-only mode: they record what they would do, but block nobody |
| CAE office-only rule | A sixth policy, created but switched off |
| Face Check | Not set up. It's a paid feature, done by hand in the portal |

Three problems came up on the way:

- **The office-only rule can't run in report-only mode.** Microsoft Graph refused it, so it had to be created switched off.
- **The first CAE setting I tried is no longer supported.** I used the strict location setting instead.
- **The five policies couldn't be switched on.** The tenant still used Microsoft's security defaults, and those must be turned off first.

So the settings are proven, but the full journey isn't. A real passkey sign-in, a Face Check recovery and policies that really block someone still need testing.

## The big picture

- **Before:** "Let's ask the employee to approve a prompt, and hope they aren't fooled."
- **After:** "Let's give them nothing to approve, check the laptop, look for risk, and check a face before we help anyone back in."

To go deeper, read the [architecture diagram](architecture/diagram.md) for how it fits together, the [decision record](architecture/adr-001-auth-strength-vs-require-mfa.md) for why, and the [threat notes](architecture/threat-notes.md) for the risks.
