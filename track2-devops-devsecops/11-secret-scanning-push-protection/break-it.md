# T2·11 · Break it: "It's used in tests"

**The one change:** a developer's push is refused. GitHub asks why the key should go in anyway. They pick the first answer.

> ◉ **It's used in tests** · ○ It's a false positive · ○ I'll fix it later

## Replay it

```powershell
./scripts/break-it.ps1 -Phase Open       # refused, one reason, pushed again
./scripts/break-it.ps1 -Phase Restore    # finds it, reopens it, rotates the key
```

| | Before | Waved through | Restored |
|---|---|---|---|
| Push protection | on | **still on** | on |
| Open alerts | 0 | **still 0** | 0 |
| The key | not in the repo | **in a public repo, and it works** | in the history, and it's dead (401) |

**Run live on 2026-12-24** ([log](evidence/live/break-it-and-verify.txt)). Read the button on GitHub's own page: *Allow me to **expose** this secret*.

![The three answers, and the button](guide/img/g4-bypass-page.png)
![Open alerts: none](guide/img/g6-none-open.png)
![The same list with bypassed:true](guide/img/g6-bypassed.png)

## Why it works

The person who's blocked is also the person who decides. And the alert is **born closed**: "used in tests" and "false positive" both create an
alert that's already resolved. Only "I'll fix it later" leaves one open. So the most honest answer is the only one that shows up on your
dashboard.

## What closes it for good

1. **Delegated bypass** (paid, step 7): a named team says yes or no. The person who pushed can only ask.
2. **On the free plan:** look at the closed ones too. Filter alerts with `bypassed:true`, or run `scripts/triage-alerts.ps1` every week.
3. Close an alert as "used in tests" only when the key **has been tested and doesn't work**.
