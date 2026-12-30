# T1·18 · Break it: the policy nobody switched on

> **Not run live yet (2026-12-29).** Tested offline only. What's below is what we expect.

**The story:** the device policy went out in simulation, which is the right way to start. The reports looked good. Everybody
thought somebody else had switched it on.

## The one-line diff

`scripts/config.psd1`:

```diff
-    DevicesMode = 'Enable'
+    DevicesMode = 'TestWithNotifications'
```

Then `.\scripts\deploy.ps1 -Enforce -Only Devices`. In the portal: **Data loss prevention > Policies > T1-18 Devices > Edit policy >
Policy mode > Run the policy in simulation mode**.

## Replay it safely

On the test laptop, signed in as the pilot user:

1. Open `samples/one-code.txt`. Copy the text. Every code in it is made up.
2. Open an AI website from the *Generative AI Websites* group in Edge. Paste into the box. **Don't press send.**

The text lands in the box. The match is on the simulation dashboard, and the paste still went through.

## What catches it

```powershell
.\scripts\verify.ps1 -Enforced
```

One line turns red: *Devices policy is switched on (simulation: it blocks nothing)*. `verify.ps1` reads the mode from Purview, not from
the config, so the change can't hide.

## Restore

Undo the diff, run `.\scripts\deploy.ps1 -Enforce -Only Devices`, then `.\scripts\verify.ps1 -Enforced`: 0 FAIL. Give the laptop time to
pick up the change, then paste again. This time it should be stopped.
