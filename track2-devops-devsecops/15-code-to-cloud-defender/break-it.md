# T2·15 · Break it: one repo isn't connected

**The one change:** the list of what we're allowed to look at.

```diff
- ["*"]
+ ["quillon-subtitles", "quillon-recommender"]
```

In Defender for Cloud, the same thing happens when the connector covers some organizations or repos only. Somebody opens a new organization for a project, and nobody
thinks of the connector.

## Replay it

```powershell
./scripts/break-it.ps1 -Phase Open       # the exposed repo falls off the list
./scripts/break-it.ps1 -Phase Restore    # and comes back
```

| | Connected | Not connected | Restored |
|---|---|---|---|
| Alerts in the list | 3 | 3 | 3 |
| Code on the internet, as far as we know | 1 | **0** | 1 |
| Number one | `quillon-watch` | **`quillon-subtitles`** | `quillon-watch` |
| The hole on the public site | open | **still open** | open |

**Run live on 2026-12-24** ([open](evidence/live/break-open.txt), [restore](evidence/live/break-restore.txt)). It changes our own list, in `state/connected.json`. Nothing changes in Azure or on GitHub.

![Nothing on the internet, it says](guide/img/i7-open.png)
![Connected again](guide/img/i7-restore.png)

## Why it works

The alert doesn't disappear. Its **reason** does. Without a connection, nobody knows that the code runs on the internet, so it's one of 12,000 again. And the dashboard looks
better than yesterday: zero on the internet.

## What closes it for good

1. Say **"not connected"** out loud. It's a third answer, next to "runs" and "doesn't run". Our tool puts it above "not running".
2. Count from the cloud side too: **which running apps have no known repo?** An image without a label is a question, not a detail.
3. **All existing and future organizations**, if your company allows it. We chose "existing" for a lab.
