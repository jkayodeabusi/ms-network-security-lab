# T1·04 · Break it: one person instead of a group

**The story:** the sponsor group feels slow. Two people, two opinions. So somebody puts the project lead down as the only
sponsor, "for now". In June the project ends, and the project lead moves to another company.

**Run live on 2026-12-25:** exactly 1 FAIL, then 0 FAIL after the restore. Output: `evidence/live/break-it-*.txt`.

## The one-line diff

`scripts/config.psd1`:

```diff
-    SponsorType = 'Group'
+    SponsorType = 'Person'
```

Then `.\scripts\deploy.ps1 -SponsorOnly`. It makes the test user *T1-04 Project Lead* the only sponsor.

![One person as the only sponsor](guide/img/t1-04-break-it-one-person.png)

## Replay it safely (dev tenant only)

The project lead leaves: **Entra ID > Users > T1-04 Project Lead > Delete**. It's a test user. Nobody signs in as them.

Then let the agent work a shift:

```powershell
.\scripts\run-agent.ps1 -Which New
```

It still gets a token. It still reads the loan applications. **Nothing stopped, and nobody was told.** That's how Cresswick got its
first orphan.

What's different this time: the hidden line still can't reach the board papers, because the key is small.

![The agent still works, with nobody behind it](guide/img/t1-04-break-it-run.png)

## What catches it

```powershell
.\scripts\verify.ps1
```

One line turns red: *At least two people answer for the agent (0 who still work here)*. It's already red while the project lead
is still there, with a 1. **One person is an orphan with a delay.**

![verify.ps1: one FAIL](guide/img/t1-04-break-it-verify.png)

`verify.ps1` doesn't read `SponsorType` from the config. The rule is fixed in the script, so changing the config can't hide
the change.

The inactivity policy (Step 7) would **not** catch this. The agent is busy, so it isn't inactive.

## Restore

Undo the diff and run `.\scripts\deploy.ps1 -SponsorOnly`. Run `verify.ps1` again: 0 FAIL.
