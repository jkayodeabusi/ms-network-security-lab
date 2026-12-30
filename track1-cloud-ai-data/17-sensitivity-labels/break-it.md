# T1·17 · Break it: a label with no lock

**The story:** somebody can't print a trial file. The quick fix is to take the encryption off the label. The header and the
watermark are still there, so it still looks protected.

**Run live on 2026-12-30** as far as `verify.ps1`: exactly 1 FAIL, then 0 after the restore. The replay as the contractor (steps 2 to 4)
has not been run.

## The one-line diff

`scripts/config.psd1`:

```diff
-    TrialLabelProtection = 'Encrypt'
+    TrialLabelProtection = 'MarkOnly'
```

Then `.\scripts\deploy.ps1 -LabelOnly`.

## Replay it safely (dev tenant only)

1. Give it time. Label changes can take up to 24 hours.
2. As the clinical scientist, put *T1-17 Trial Restricted* on a **fresh copy** of the Phase III results. Don't reuse the old
   one: it may keep the lock it already has.
3. As the contractor, open the copy. The page says TRIAL RESTRICTED. Select some text and copy it: it works.
4. With a Copilot licence, ask Copilot to summarise it. Nothing in the label stops it now.

## What catches it

`.\scripts\verify.ps1` turns one line red: *It locks the file, and Copilot cannot summarise it for a contractor (no encryption:
marking only)*. The rule is fixed in the script. It doesn't read the config, so changing the config can't hide the change.

## Restore

Undo the diff, run `.\scripts\deploy.ps1 -LabelOnly`, and run `verify.ps1` again. Then put the label on the copy again.
