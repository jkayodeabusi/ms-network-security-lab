# ADR-004: Owner on request, and a key behind glass

**Status:** accepted · **Episode:** T2·04 · **Date:** 2026-12-24

## Decision
**Normal days: no standing enterprise owners among people.** The owner group in Entra is eligible through Privileged Identity Management (T1·02):
approval by a second person, two hours, a reason. Activating it provisions the group to GitHub, usually in 2 to 10 minutes.

**When Entra itself is down:**

| Key | Doesn't depend on | Kept |
|---|---|---|
| GitHub **setup user** and its second factor | Entra | safe 1 |
| GitHub **recovery codes** (single use, 24 hours) | Entra | safe 2, different holder |
| Two Entra **emergency accounts**, cloud-only | federation, and normal Conditional Access | as Microsoft recommends |
| Enterprise Server local admin | the cloud | inside the isolated network |

Any use raises an alert to a person. Test twice a year, then replace the used recovery code.

## What we give up
An owner task takes a few minutes longer. Two people must be reachable in an emergency.

## Not proven here
We haven't measured how long activation takes with GitHub's Entra app. Time it in a trial before you promise a number.
