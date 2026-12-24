# T2·12 · Break it: "We only block errors"

**The one change:** the gate stays on. Somebody finds it too strict, and turns one of its two menus down.

```diff
- { "tool": "CodeQL", "alerts_threshold": "errors", "security_alerts_threshold": "high_or_higher" }
+ { "tool": "CodeQL", "alerts_threshold": "errors", "security_alerts_threshold": "none" }
```

## Replay it

```powershell
./scripts/break-it.ps1 -Phase Open       # the gate goes down, a page with the old hole is merged
./scripts/break-it.ps1 -Phase Restore    # the gate goes up, the page goes out, the same pull request is refused
```

| | Right gate | "Errors only" | Restored |
|---|---|---|---|
| Ruleset | active | **still active** | active |
| The alert | warning · security **high** | the same | the same |
| The CodeQL check | red | **red** | red |
| The merge | refused | **goes through** | refused |

**Run live on 2026-12-24** ([log](evidence/live/scripts.txt)). GitHub's security bot even commented on the bad line. It was merged one moment later.

![Merged, with the security comment on it](guide/img/g7-merged.png)
![The red check that nobody required](guide/img/g7-check.png)
![Restored: the same page never got in](guide/img/g7-refused.png)

## Why it works

An alert can have **two** labels. *Severity* is Error, Warning or Note: every result has one. *Security severity* is Critical, High, Medium or Low:
how bad it is if someone uses the hole. A finding can be a warning **and** high. The gate has one menu for each.

And the red check? It's only a check. Nobody made it required. The ruleset decides, not the colour.

## What closes it for good

1. Set **Security alerts** to *High or higher*, for **every** tool in the rule.
2. Put the ruleset in Git and give the file an owner (T2·02).
3. Read `rulesets` back every week. "Is it on?" is the wrong question. "At which level?" is the right one.
