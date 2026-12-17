# T2·06 · Break it: the tag moves under you

The March 2025 attack moved existing version tags of a popular action to a malicious commit, so every workflow that
said `@v35`-style refs ran new code (facts H1–H4). This replays the move on an action **you own** in the test org.

**The one-line change** (no diff in your workflows at all, that's the point):

```text
setup-tool  refs/tags/v1:  <original commit>  →  <new commit that prints TAG-REWRITTEN-MARKER>
```

## Replay it

```powershell
./scripts/break-it.ps1 -WhatIf     # shows the tag move and the two runs, changes nothing
./scripts/break-it.ps1             # phase 1, before apply-org-policy.ps1
./scripts/apply-org-policy.ps1
./scripts/break-it.ps1             # phase 2, policy on
```

| Phase | quillstack-legacy (`@v1`, no lockfile) | quillstack-sdk (`@v1` + `actions.lock`) |
|---|---|---|
| 1 · policy off | **runs the new code**: `TAG-REWRITTEN-MARKER` in the log | runs the **locked** commit: no marker (or the run is rejected) |
| 2 · policy on | **fails**: SHA pinning / Require lockfile blocks it before any step runs | still runs the locked commit: no marker |

`verify.ps1` Step 10 reads both phases from `state/break-it.json`.

## Restore

```powershell
./scripts/break-it.ps1 -Restore    # moves v1 back to the original commit and deletes the rewrite branch
```

## Why the locked repo is safe

The lockfile recorded the commit `v1` pointed at when you locked it. At run time "the locked commit is what runs", and
a commit that's no longer reachable from the recorded tag is rejected (facts P3). Moving the tag changes nothing in
the locked repo's runs, and the next `gh actions-lock --verify` on a pull request tells you the tag moved.
