# T1·05 · Designing a Zero Trust Identity Architecture with Microsoft Entra

**Architecture checkpoint. Design only: nothing in this folder is deployed or tested.** It reuses the controls built in T1·01 to T1·04.

Interactive design: [architecture/solution-report.html](architecture/solution-report.html)

## The problem
An insurer buys a smaller broker. The broker has its own Microsoft Entra tenant and its own on-premises Active Directory.
The broker's people need the insurer's claims system on Monday. Nobody knows yet how clean the broker's AD is.

**The question: how do we let them in without trusting their whole AD?**

## Three designs
| Design | What it does | Good | Bad | Verdict |
|---|---|---|---|---|
| A. Trust the forest | AD forest trust, sync both into one place | Old apps keep working | A break-in on their side can reach ours | No |
| B. Guests through a narrow door | B2B with cross-tenant access, chosen people, chosen apps | Fast, reversible, their AD stays theirs | Two tenants to run; we rely on their MFA | **Day one** |
| C. One tenant later | Cloud Sync their forest into our tenant, then migrate data | One set of policies | A migration project; needs a clean AD first | **Planned end state** |

## Design rules
1. No forest trust for this acquisition.
2. Guests get named apps only, with an end date.
3. Trust their MFA only if we then require phishing-resistant strength.
4. No synced account ever holds an admin role. Admins are cloud-only and work from a privileged access workstation.
5. Their AD keeps its own tier 0 until it is hardened. Then, and only then, it is synced.
6. A voice on the phone is not proof. Help desk resets ask for a Verified ID check.

## Where each piece was built
| Piece | Episode |
|---|---|
| Passkeys, Conditional Access, help desk reset | T1·01 |
| PIM and access reviews | T1·02 |
| Apps without secrets (the broker's apps) | T1·03 |
| Agent identities | T1·04 |

## Not covered or not run
- No tenant or AD was configured for this episode.
- Licences needed for the design: Entra ID P1 for cross-tenant trust settings and Conditional Access; Entra ID Governance for access packages; Face Check is an add-on. Check current pricing before buying.
- Data migration between tenants is named, not designed.
