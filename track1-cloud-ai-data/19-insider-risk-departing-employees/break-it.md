# T1·19 · Break it: HR forgets one person

**The one-line change** in `scripts/config.psd1`, on the colleague's line:

```diff
-        @{ Alias = 't119.colleague'; ... InHrFeed = $true }
+        @{ Alias = 't119.colleague'; ... InHrFeed = $false }
```

Two people have resigned. Both are in the policy. Both download the same files. HR's nightly file mentions only one of them.

> **Do this first, before the good run.** A trigger can't be taken back. Once Purview has heard that the colleague resigned, you can't make
> it forget.

## Run it

1. Make the change, then run `.\scripts\upload-hr.ps1`. It says `1 of 2 leavers`.
2. Run `.\scripts\verify.ps1`. Expect **exactly 1 FAIL**:

   `Every leaver HR knows about has reached Purview · 1 of 2, missing: t119.colleague`

3. Sign in as each test user and download the same files from the **T1-19 Formulations** site.
4. Wait for the policy to catch up. We'll write the real time here after the live run.
5. Open **Insider Risk Management > Users**. The chemist should be there. The colleague shouldn't, and there should be no error about them.

The policy looks healthy, because one record did arrive. Purview can't warn you about a person it has never heard of.
Only a check against HR's own list finds the gap, and that's what `verify.ps1` does.

## What if the account gets deleted?

There's another trigger, **User account deleted from Microsoft Entra ID**. It needs a policy that covers every user, so this lab's group-only policy can't use it.
Even where you can, the colleague comes into scope only on the day the account is deleted. By then they've gone, and so have the files.

## Put it back

1. Change `$false` back to `$true`, then run `.\scripts\upload-hr.ps1` again. It says `2 of 2 leavers`.
2. Run `.\scripts\verify.ps1`. Expect **0 FAIL**.
3. Check the colleague again later. With the look-back set to 90 days, the policy should pick up the downloads they'd **already** made.
   Microsoft documents this. We still have to see it in our own run.

**Status:** steps 1 and 2 and the restore pass offline, against a pretend tenant. Steps 1 and 2 also ran live on 2026-12-30, with exactly the FAIL shown above. Both test users downloaded the files the same day. The wait for the alert and the live restore are still to come.
