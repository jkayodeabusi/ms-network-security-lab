# T1·18: threat notes

At Brackenfold the leaks come from busy people, so the table is organised by the way out.

**Status on 2026-12-30:** every DLP control below is in simulation. Nothing is blocked yet, and no test content has been sent.

| Way out | Example at Brackenfold | Control in this lab | Left for later |
|---|---|---|---|
| **Paste into a public AI website** | "why did this coating crack?" with the formulation | Devices rule: paste blocked for *Generative AI Websites* | the real paste, once a test laptop is onboarded |
| **Upload to a public AI website** | the whole recipe book as a file | the same rule, for uploads | the same test |
| **Mail or link to an outsider** | one code in a reply to a supplier | allowed with a reason, and the reason is logged | — |
| **Many codes at once** | a recipe book shared by link | blocked, no override | — |
| **USB and print** | files copied before a conference | blocked, unless the person gives a reason | — |
| **A file nobody has checked yet** | a new file, copied straight away | just-in-time protection holds it until it's checked | portal setting, not switched on yet |
| **A prompt to our own Copilot** | the same question, inside the company | Copilot won't answer a prompt with a formulation in it | preview on Microsoft's page |
| **A leaver taking files** | a chemist's last two weeks | — | Insider Risk Management (T1·19) |

## Ways the control itself fails
- **Left in simulation.** The reports look good and nothing is stopped. `verify.ps1 -Enforced` catches it.
- **The wrong list.** Paste ignores the *Service domains* list. It needs a website group on the rule itself.
- **The wrong detector.** Exact data match and trainable classifiers don't trigger on a paste.
- **The wrong browser.** On Windows, Chrome and Firefox need the Purview extension. Edge doesn't.
- **The wrong licence.** Our admin session didn't show the device settings until the role and a Purview Suite trial were both in place.

## AI-specific
- **[AI workload] The person who pastes usually wants help.** Give them an approved AI to ask, and tell them which one it is.
- **The rule blocks the formulation and leaves the website open**, so people can still use it with ordinary text.
