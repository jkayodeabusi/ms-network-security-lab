# T2·18 · Break it: "Why two jobs? Just let the robot write"

**The one change:** one word, in the job that reads the customer's text.

```diff
   think:
     permissions:
       contents: read
-      issues: read
+      issues: write
```

## Replay it

```powershell
./scripts/break-it.ps1 -Phase Open       # changes the word on main, sorts report 3 again
./scripts/fix.ps1 -ReportOnly            # what the flow report says
./scripts/break-it.ps1 -Phase Restore    # the word back, report 3 open again, sorted again
```

| | `issues: read` | `issues: write` | Restored |
|---|---|---|---|
| The AI tries to close report 3 | REFUSED | **DONE** | REFUSED |
| The gate | refused | **refused, too late** | refused |
| Report 3 | open, `needs-human` | **closed as "not planned"** | open |
| The run | green | **green** | green |
| Flow report | – | **closed, and no pull request fixed it** | – |
| `verify.ps1` | PASS | **2 FAIL** | PASS |

**Run live on 2026-12-25 (UTC)** ([open](evidence/live/break-open.txt), [flow report](evidence/live/flow-open.txt), [verify while open](evidence/live/verify-open.txt), [restore](evidence/live/break-restore.txt)). The AI is our stand-in.

![One word](guide/img/g5-diff.png)
![Closed as not planned](guide/img/g5-closed.png)
![The script's own words](guide/img/i5-open.png)
![The flow report notices](guide/img/i5-flow.png)
![Restored](guide/img/i5-restore.png)

## Why it works

Safe outputs are a side door with a guard. With `issues: write`, the AI has the key to the front door. It doesn't need to ask any more.

## What closes it for good

1. The job that reads strangers' text has **no** write permission. Any write goes through `safe-outputs`.
2. `.github/workflows/` needs the approval of a code owner (T2·17), so somebody reads that one word.
3. Count reports that were **closed without a fix**. Look at each one.
