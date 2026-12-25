# T2·14 · Break it: "Let the teams clean up themselves"

**The one change:** one line in the configuration.

```diff
- "code_scanning_delegated_alert_dismissal": "enabled",
+ "code_scanning_delegated_alert_dismissal": "disabled",
```

In the portal the same line is called **Prevent direct alert dismissals**.

## Replay it

```powershell
./scripts/break-it.ps1 -Phase Open       # the line changes, and a helper bot runs in four repos
./scripts/break-it.ps1 -Phase Restore    # the line goes back, the alerts are opened again, the bot tries once more
```

| | Line on | Line off | Restored |
|---|---|---|---|
| CodeQL, the gate, the configuration | on | **still on** | on |
| Open alerts | 4 | **0** | 4 |
| Fixed by the helper | – | **0** | – |
| What the helper hears | – | closed, 4 times | **refused, 4 times** |

**Run live on 2026-12-24** ([open](evidence/live/break-open.txt), [restore](evidence/live/break-restore.txt)). All four alerts are rated high.

![The configuration, with the line off](guide/img/g7-config-off.png)
![Zero open](guide/img/g7-closed.png)
![Closed by a bot as "won't fix", without a word](guide/img/g7-alert.png)
![The scripts' own words](guide/img/i7-open.png)

After the restore:

![Refused](guide/img/g7-refused-log.png)
![The alert is back](guide/img/g7-restored.png)
![The scripts' own words](guide/img/i7-restore.png)

## Why it works

"Zero open alerts" has two roads: fix the hole, or close the alert. A dashboard that counts open alerts can't tell them apart. And everybody with write
access may close an alert, bots too. The helper's token had `security-events: write`, the same right that every scan needs to upload its results.

## What closes it for good

1. **Prevent direct alert dismissals**, in an **enforced** configuration. Then a repo admin can't switch it off again.
2. Ask for the dismissed alerts, not only for the open ones: `node tools/dismissed.mjs alerts.json`. Who, how many, how fast, and with which comment?
3. Count **fixed**, not **closed**.
