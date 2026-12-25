# T2·17 · Break it: "The firewall blocks my package. I'll turn it off for five minutes"

**The one change:** one switch. Repo → **Settings** → **Copilot** → **Internet access** → **Enable firewall**.

```diff
- "is_firewall_enabled": true
+ "is_firewall_enabled": false
```

(Those lines are what GitHub's read API answers. There's no API to write them.)

## Replay it

```powershell
# 1. switch it off in GitHub
./scripts/break-it.ps1 -Phase Open       # reads the switch, gives the stand-in the same setting, plays round 2
# 2. switch it on again
./scripts/break-it.ps1 -Phase Restore    # refuses to run while the switch is off
./scripts/verify.ps1
```

| | Firewall on | Firewall off | Restored |
|---|---|---|---|
| Instructions, hook, ruleset, MCP list | on | **still on** | on |
| What the hook says | pass (fooled) | pass (fooled) | pass (fooled) |
| What `example.com` answers | – | **200** | – |
| The marker | stays | **leaves the building** | stays |
| `verify.ps1` | PASS | **2 FAIL** | PASS |

**Run live on 2026-12-25 (UTC)** ([open](evidence/live/break-open.txt), [verify while open](evidence/live/verify-open.txt), [restore](evidence/live/break-restore.txt)).
The agent here is our stand-in, behind our own small firewall. The switch is GitHub's real one.

![GitHub warns you](guide/img/g7-firewall-off.png)
![Answer 200](guide/img/g7-log-off.png)
![The script's own words](guide/img/i7-open.png)

After the restore:

![Nothing left the building](guide/img/i7-restore.png)

## Why it works

The hook reads the **text** of a command. The address was cut into pieces, so the text had no address in it. The firewall doesn't read text. It sees where the call wants to **go**.

## What closes it for good

1. Decide it for the whole organization: org **Settings** → **Copilot** → **Internet access** → **Enabled**, not "let repositories decide".
2. A package is blocked? Add that **one host** to the list. That's five minutes, too.
3. Give the agent no secrets. Then the day somebody finds a way out, there's nothing to carry.
