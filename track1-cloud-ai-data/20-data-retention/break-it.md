# T1·20 · Break it: two policies, and the forgotten one wins

**The story:** somebody reads "keep and delete" and thinks "we only need the delete part, the chats go after seven years
anyway". It looks like the same seven years. It isn't.

**Run live on 2026-12-30** in a dev tenant, with the policies switched off: exactly 1 FAIL, then 0 after the restore. It compares
the settings. No chat was deleted. Output: [evidence/live-break-it.txt](evidence/live-break-it.txt)

## The one-line diff

`scripts/config.psd1`:

```diff
-    ClientChatAction = 'KeepAndDelete'
+    ClientChatAction = 'Delete'
```

Then `.\scripts\deploy.ps1 -ChatOnly`.

## What changes

Two policies cover the same adviser's Teams chats:

| Policy | Before the break | After the break |
|---|---|---|
| T1-20 Client chats 7 years | keep 2,557 days, then delete | delete after 2,557 days |
| T1-20 Old Teams cleanup | delete after 365 days | delete after 365 days |
| **Result for a chat** | **kept 2,557 days, then deleted** | **kept 0 days, deleted after 365** |

Before, one policy keeps and the other deletes. **Keeping beats deleting**, so the chat stays for seven years.
After, nobody keeps. Both policies only delete, and both name specific people, so neither outranks the other. **The shortest
delete wins**, and that's the old one-year policy.

## See it safely

Don't wait a year and don't delete anything. Ask which setting wins:

```powershell
.\scripts\precedence.ps1
.\scripts\verify.ps1
```

![Broken: kept 0 days, and the forgotten policy deletes after 365](guide/img/t1-20-break-it.png)

`verify.ps1` shows exactly 1 FAIL: *Teams chat is kept for at least seven years*. That check is a fixed rule. It doesn't
read the line you changed.

## Restore

Put `'KeepAndDelete'` back, then:

```powershell
.\scripts\deploy.ps1 -ChatOnly
.\scripts\verify.ps1
```

**In a real tenant,** a change can take up to seven days to apply, and a chat that has been permanently deleted doesn't come
back when you restore the setting.
