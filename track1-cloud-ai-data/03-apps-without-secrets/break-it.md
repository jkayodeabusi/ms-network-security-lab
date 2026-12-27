# T1·03 · Break it: one permission on the wrong list

**The story:** three weeks after the clean-up, it's the busiest week of the year. A new assistant needs mail access, and
the request form takes a day. Someone adds `Mail.Read` to the "low impact" list, "just until Friday". The consent setting
still looks perfect. But now any person can say yes to mail access again.

**Run live on 2026-12-25** in a dev tenant: exactly 1 FAIL, then 0 FAIL after the restore.

## The one-line diff

`scripts/config.psd1`:

```diff
-    LowImpactScopes   = @('openid', 'profile', 'email', 'offline_access', 'User.Read')
+    LowImpactScopes   = @('openid', 'profile', 'email', 'offline_access', 'User.Read', 'Mail.Read')
```

Then `.\scripts\deploy.ps1 -ConsentOnly` (Steps 3 and 4 only, a few seconds). In the portal: **Entra ID > Enterprise apps
> Consent and permissions > Permission classifications > Low > Add permissions**.

![Mail.Read on the low impact list](guide/img/t1-03-break-it-mail-read-low.png)

Entra accepts it without a warning. It only refuses permissions that need an admin's consent, and `Mail.Read` doesn't.

## Replay it safely (dev tenant only)

`.\scripts\plant-before.ps1` puts the simulated app's grants back, the same records a click on Accept leaves behind.
The app has no code and no credential, so nothing is read.

To see the real consent screen, follow guide Step 3b as a test user. You have to do that one: it needs a person signing in.

## What catches it

```powershell
.\scripts\verify.ps1
```

![verify.ps1: exactly one FAIL](guide/img/t1-03-break-it-verify.png)

The setting itself still passes. The list behind it fails. If you also replayed the grants, Step 2 fails too.

`verify.ps1` doesn't read the list from the config file. The rule is fixed in the script, so changing the config can't
hide the change.

## Restore

Undo the diff and run `.\scripts\deploy.ps1 -ConsentOnly`. It takes the extra mark off. Then run `revoke-app.ps1` if you
replayed the grants, because **the setting only stops new consents**. Run `verify.ps1` again: 0 FAIL.

Fix the complaint with a faster answer, not an open door: a second reviewer, and a short list of approved apps.

## What we tried first, and why it isn't the break-it

The first plan was to set `UserConsentPolicy` back to `microsoft-user-default-legacy`, "allow user consent for apps".
On 2026-12-25, in our tenant:

- The update succeeded, and the audit log recorded the legacy value.
- Reading it back showed `microsoft-user-default-recommended`, "Let Microsoft manage your consent settings".
- The portal no longer offered "allow user consent for apps". It showed "Let Microsoft manage" as selected.

Microsoft's page still lists the legacy value, and we found no notice about a change. We don't know which rule Entra really
applies in that state. That's why `deploy.ps1` now reads the setting back and prints what is stored.
