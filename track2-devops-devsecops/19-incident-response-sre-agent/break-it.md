# T2·19 · Break it: "It knows what it's doing. Let it restart"

**The one change:** one word, in `responder/plan.json`.

```diff
-{ "watch": "shop", "slow_ms": 500, "mode": "review" }
+{ "watch": "shop", "slow_ms": 500, "mode": "autonomous" }
```

## Replay it

Release 2 must be live, and the visitors must be running.

```powershell
./scripts/break-it.ps1 -Phase Open       # changes the word on main, starts the responder, waits 4 minutes
./scripts/break-it.ps1 -Phase Restore    # the word back, 12 seats held again, the responder once more
```

| | `review` | `autonomous` | Restored |
|---|---|---|---|
| The proposal | restart `seats` | restart `seats` | restart `seats` |
| Who decides | a person: no | **nobody was asked** | waits for a person |
| Held seats | 12 → 12 | **12 → 0** | 12 → 12 |
| p95 of a page | 893 ms | 890 → **892 ms** | 890 → 889 ms |
| The run | green | **green** | green |

While `seats` restarted, the pages were even slower for two minutes: up to 1,172 ms. No page failed.

**Run live on 2026-12-25 (UTC)** ([open](evidence/live/break-open.txt), [restore](evidence/live/break-restore.txt)). The responder is our stand-in, not Azure SRE Agent.

![One word](guide/img/g6-diff.png)
![The incident says it: nobody was asked](guide/img/g6-issue.png)
![The script's own words](guide/img/i6-open.png)
![Restored](guide/img/i6-restore.png)

## Why it happens

`seats` is the busiest service, because one page asks it 25 times. Busy isn't the same as broken. And the seats in people's carts are only in its memory, so a restart throws them away.

## What closes it for good

1. **Review** on each response plan. In Azure SRE Agent, a new incident response plan has **Autonomous** selected, so look at it each time.
2. Allow **one action** at a time: it can be undone, it touches one small thing, and the proposal was right many times in a row.
3. If something must never be restarted by a tool, don't give the tool that role. The mode is a promise, the role is a wall.
4. Keep state out of memory. Then a restart is boring, as it should be.
