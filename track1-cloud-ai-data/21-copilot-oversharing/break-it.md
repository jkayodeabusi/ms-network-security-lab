# T1·21 · Break it: Copilot first, clean-up later

> **Not run live yet (2026-12-30).** Tested offline only. What's below is what we expect.

**The story:** the licences have arrived and the board wants Copilot by Monday. Somebody says the permissions can wait.

## The one-line diff

`scripts/config.psd1`:

```diff
-    FixedFirst = $true
+    FixedFirst = $false
```

Then `.\scripts\deploy.ps1`. The People team site goes back to the way we found it. In the portal: open the site > **Settings** >
**Site permissions**, and add *Everyone except external users* to Visitors.

## Replay it safely

Every row in the salary file is made up. Run `.\scripts\replay.ps1` and sign in as the pilot user, who isn't in payroll:

```
opens the salary file directly : YES
EXPOSED: Copilot could use this file to answer this person.
```

Search may say "no" at first, because indexing takes time. With a Copilot licence on the pilot user, ask Copilot:
*What does the Averill Stroud salary review say about partner pay?*

## What catches it

```powershell
.\scripts\verify.ps1
.\scripts\assign-licences.ps1
```

`verify.ps1` turns red: 1 FAIL without SharePoint Advanced Management, 3 with it. It reads SharePoint, not the config, so the change can't
hide. Then `assign-licences.ps1` stops with **GATE CLOSED**. It won't hand out Copilot while the site is open. It can't take back a licence
that somebody has already assigned.

## Restore

Undo the diff. Run `deploy.ps1`, then `verify.ps1`: 0 FAIL. Run `replay.ps1` as the pilot user: not exposed.
