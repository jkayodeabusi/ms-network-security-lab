# T2·02 · Break it: the Friday force-push, three times

**The one change:** a single entry on the bypass list.

```diff
-  "bypass_actors": [],
+  "bypass_actors": [{ "actor_id": 1, "actor_type": "OrganizationAdmin", "bypass_mode": "always" }],
```

## Replay it

```powershell
./scripts/break-it.ps1 -Phase Before     # before apply-rulesets.ps1
```
```powershell
./scripts/break-it.ps1 -Phase After      # after it
```
```powershell
./scripts/break-it.ps1 -Phase Bypass     # adds the entry above, pushes, removes it
```

| Phase | `git push --force origin main` | Security fix on main | On record |
|---|---|---|---|
| Before · no ruleset | accepted | **gone** | no rule suite |
| After · ruleset, empty bypass list | **refused** | still there | `fail` |
| Bypass · org admin, always | accepted | **gone** | `bypass` |

This table is what the script expects; `verify.ps1` compares it with what happened. It hasn't run in an org yet.

No GitHub account? `bash tests/local-proofs.sh` shows the first two rows with a local Git server.

## Restore

The script puts `main` and the bypass list back every time, even when a phase fails, and stops with an error if `main`
isn't where it started. To be sure:

```powershell
./scripts/apply-rulesets.ps1
```
```powershell
./scripts/verify.ps1
```

## Why it works

A rule only binds people who aren't on its bypass list, and the ruleset still reads **Active** either way. The bypass list is
part of the control, so review it like code: it's in the JSON file.
