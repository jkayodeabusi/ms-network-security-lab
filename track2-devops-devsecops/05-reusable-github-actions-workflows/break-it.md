# T2·05 · Break it: a caller on `@main`

**The one-line diff** (orders-api `.github/workflows/ci.yml`):

```diff
-    uses: <org>/platform-workflows/.github/workflows/build-service.yml@v1
+    uses: <org>/platform-workflows/.github/workflows/build-service.yml@main
```

**The "reasonable" upstream change** (platform-workflows, on `main`, no new tag): the input `node-versions` is renamed
to `node-matrix`.

## Replay it safely (test org only)

```powershell
./scripts/break-it.ps1 -WhatIf     # shows the two edits and the two runs, changes nothing
./scripts/break-it.ps1             # makes them and starts both callers
```

What you should see:

| Repo | References | Result |
|---|---|---|
| orders-api | `@main` | **failure**: the caller passes an input the reusable workflow no longer declares |
| payments-api | `@v1` | **success**: the tag still points at the old contract |

That's the whole lesson in two rows. At 200 repos, every caller on `@main` goes red in the same minute.

## Restore

```powershell
./scripts/break-it.ps1 -Restore    # reverts the rename on main, puts orders-api back on @v1
./scripts/verify.ps1               # Step 8 is PASS again
```

## The fix you keep

- The platform team releases with tags (`v1`, `v2`) and makes breaking changes only in a new major.
- Callers pin `@v1`. The most sensitive pipelines pin the **full commit SHA** of the reusable workflow, because a tag
  can be moved (T2·06 shows a moved tag).
- Workflow lockfiles (`actions.lock`, T2·06) pin **actions**, not reusable workflows. For a reusable workflow, the ref
  in `uses:` is the only pin you have (facts.md A25).
