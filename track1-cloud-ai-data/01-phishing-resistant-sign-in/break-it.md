# T1·01 · Break-it: the "temporary" exclusion that never left

**The story:** during the pilot, someone added the claims pilot group to the CA exclusions "just for a week, while
people register passkeys". It never came out. The MFA-fatigue attack from the hook works again for everyone in that
group.

## The one-line diff (`scripts/config.psd1`)

```diff
-    ExtraExcludeGroupNames = @()
+    ExtraExcludeGroupNames = @('T1-01 Claims pilot')
```

Then re-run `.\deploy.ps1`. Every T1-01 policy now excludes the pilot group.

## See it break (safely)

1. Run `.\verify.ps1`. Steps 8–13 turn **FAIL** with "non-break-glass exclusion".
2. Sign in as `t101.claims1` (dev tenant), then go to **Entra ID > Sign-in logs > that sign-in > Report-only**. The
   phishing-resistant policy now shows **Not applied**: the user is excluded.
3. In the episode, the replay of the 40-prompt attack is a built scene. **Don't** prompt-bomb a real account.

## Restore

```diff
-    ExtraExcludeGroupNames = @('T1-01 Claims pilot')
+    ExtraExcludeGroupNames = @()
```

Re-run `.\deploy.ps1`, then `.\verify.ps1`. Everything is back to **PASS**.

**At work:** an exclusion is a hole with a name on it. Allow exactly one, the monitored break-glass group, and review
every other exclusion with an expiry date (access reviews come in T1·02).
