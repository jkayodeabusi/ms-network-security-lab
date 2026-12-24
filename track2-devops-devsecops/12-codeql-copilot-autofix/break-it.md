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

**These are the expected results. They haven't been run live yet.** The scripts ran against a fake GitHub on this machine.
The alert itself is proven: the real CodeQL finds the new page and calls it a warning, security 8.8 ([results](evidence/codeql-local.txt)).

## Why it works

An alert can have **two** labels. *Severity* is Error, Warning or Note: every result has one. *Security severity* is Critical, High, Medium or Low:
how bad it is if someone uses the hole. A finding can be a warning **and** high. The gate has one menu for each.

And the red check? It's only a check. Nobody made it required. The ruleset decides, not the colour.

## What closes it for good

1. Set **Security alerts** to *High or higher*, for **every** tool in the rule.
2. Put the ruleset in Git and give the file an owner (T2·02).
3. Read `rulesets` back every week. "Is it on?" is the wrong question. "At which level?" is the right one.
