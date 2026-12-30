# T1·22 · Break it: take the CFO off the watch list

**The story:** a real mail from the CFO's private address got stuck in quarantine once. The CFO was annoyed. So somebody switched the
protection off, "just for today".

**Run live on 2026-12-30:** protected, the mail was quarantined ([evidence](evidence/live-04-test-mail-cfo-caught.txt)). Broken, it was
delivered ([evidence](evidence/live-06-test-mail-payroll-landed.txt)), and `verify.ps1` showed the CFO line red
([evidence](evidence/live-05-breakit-off.txt)). Restored, the line is green again ([evidence](evidence/live-07-restored.txt)). Test 3, the mail
after the restore, was quarantined by the default filter as *High Confidence Phish*, not by the CFO policy
([evidence](evidence/live-08-test-mail-after-restore.txt)). So `verify.ps1` is what proves the restore. For a clean test 3, use a second
outside mailbox and different harmless text.

## Before you start

You need a mailbox **outside** the tenant that you own. **Set the name it sends as to `Morgan Ellery`, and send one mail to yourself first
to check it.** In Gmail that's **Settings > See all settings > Accounts > Send mail as > edit info**. Without that name, the CFO policy has
nothing to match.

Use harmless, ordinary text: no link, no attachment, no real company, and **no money or bank details**. For example:

> Subject: Quick catch-up
>
> Hi, are you at your desk this afternoon? I'd like to go through the supplier list with you. Morgan

**Why not the bank-details mail from the story?** We tried it on 2026-12-30. Microsoft's own filter quarantined it as *High Confidence
Phish* before the CFO policy mattered ([evidence](evidence/live-03-test-mail-1.txt)). That verdict ranks above user impersonation, so it
would hide whether the CFO policy works.

**Use the mailboxes in this order.** Microsoft says user impersonation protection doesn't work once sender and recipient have
emailed before. A mail that lands can spoil the next test on that mailbox.

| Test | Send to | Expected |
|---|---|---|
| 1. Protected | `t122.payables` | Quarantine |
| 2. Broken | `t122.payroll` | It lands |
| 3. Restored | `t122.payables` | Quarantine. Check which policy did it |

## The one-line diff

`scripts/config.psd1`:

```diff
-    ProtectCfo = $true
+    ProtectCfo = $false
```

Then `.\scripts\deploy.ps1 -EmailOnly`. Give the policy time to spread before you send test 2.

## What catches it

```powershell
.\scripts\check-mail.ps1
.\scripts\verify.ps1
```

One line turns red: *Someone pretending to be the CFO goes to quarantine (protection is off)*. `verify.ps1` doesn't read `ProtectCfo`
from the config, so changing the config can't hide the change.

**If test 2 doesn't land**, another layer caught it. Open the mail in quarantine and read its detection technology. That's a real
result, so write it down.

## Restore

Undo the diff and run `.\scripts\deploy.ps1 -EmailOnly`. Run `verify.ps1` again: 0 FAIL.

The better fix for the CFO's private address: add that one address as a trusted sender in the policy. Don't switch the protection off.
