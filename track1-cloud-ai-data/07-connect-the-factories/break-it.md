# T1·07 · Break it: one tunnel, no BGP

**The story:** one tunnel is simpler. It came up first try, so nobody built the second one. Then maintenance night.

**Run live on 2026-12-30.** One run of each design. Output: `evidence/live/`.

| Design | Gateway instance 0 rebooted | Uploads lost |
|---|---|---|
| Two tunnels, BGP | 27 uploads in the 4.5 minutes after | 0 (longest gap between tries 11 s) |
| One tunnel, typed routes | 61 uploads watched | 1 (longest gap between tries 18 s) |

The gap is small. A reboot you start yourself is short, and the test sends one small image every 10 seconds, so don't
read this as "one tunnel means a long outage". It shows that one tunnel drops uploads and two didn't.

## Before you break it

```powershell
.\scripts\simulate-maintenance.ps1
```

## The one-line diff

`scripts/config.psd1`:

```diff
-    Resilient = $true
+    Resilient = $false
```

```powershell
.\scripts\deploy.ps1
```

This removes the plant's second tunnel, swaps BGP for typed routes and resets the connections. Give it 5 minutes,
then run the same maintenance again:

```powershell
.\scripts\simulate-maintenance.ps1
```

`.\scripts\verify.ps1` showed 10 PASS, 5 FAIL: the second tunnel, BGP on both connections, the BGP sessions and the
learned route.

**A trap we hit:** after the change the connections said **Connected** but carried nothing, and every upload failed until
both connections were reset. `deploy.ps1` now does that reset.

## Restore

Change the line back to `$true`, then run `deploy.ps1` and `verify.ps1`. Every check should pass again.

## Honest limit

`az network vnet-gateway reset` reboots one gateway instance. It is the nearest thing to planned maintenance you can
start yourself, but it isn't the same event, and the length of the gap will differ.
