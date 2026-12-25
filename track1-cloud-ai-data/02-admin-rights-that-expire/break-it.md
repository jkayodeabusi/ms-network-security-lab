# T1·02 · Break it: the T-1 decision

**The story:** approvals at night are slow, so someone switches approval off for Owner and stretches activation to
eight hours, "just until we sort out the rota". At T-0 a compromised contractor laptop activates Owner with no
approval, removes the lock (Owner can) and deletes production.

## The one-line diff

`scripts/config.psd1`:

```diff
     OwnerPim = @{
-        RequireApproval    = $true
-        MaxActivationHours = 2
+        RequireApproval    = $false
+        MaxActivationHours = 8
         ContractEndDate    = '2027-03-31'
     }
```

Then `.\scripts\deploy.ps1`.

## Replay it safely (test subscription only)

1. Sign in as `t102.contractor` (issue a Temporary Access Pass from the Entra admin center).
2. **PIM > My roles > Azure resources > Owner > Activate.** No approval needed; 8 hours offered.
3. Try **Delete resource group** on `rg-t102-prod`: the Delete lock stops it.
4. **Locks > delete** `lock-t102-production`. Owner holds `Microsoft.Authorization/locks/*`, so this works.
5. Stop here. Don't delete the group in the demo; the point is made. (If you do, re-run `deploy.ps1`.)

## What catches it

```powershell
.\scripts\verify.ps1
```

```
Step 3  FAIL   Owner requires approval to activate  (privileged role without approval)
Step 3  FAIL   Owner activation is 4 h or less  (8 h)
```

![Terminal: the two FAIL lines](guide/img/t1-02-break-it-verify.png)

**Run live on 2026-12-25:** 30 PASS · 2 FAIL with the weak settings, 32 PASS · 0 FAIL after the restore
([break-it](evidence/live/break-it-verify.txt), [restore](evidence/live/restore-verify.txt)). The contractor sign-in
(steps 1 to 4 above) was **not** run, because it needs a person at the keyboard with a Temporary Access Pass.

`verify.ps1` doesn't take its rules from `config.psd1`: approval required and a maximum of 4 hours are fixed in the
script, so changing the config can't hide the change.

## Restore

Undo the diff, run `deploy.ps1`, then `verify.ps1`: both lines are **PASS** again. Fix the night-time problem with a
**second approver group** in another time zone, not by removing approval.
