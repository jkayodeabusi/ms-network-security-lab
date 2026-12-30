# Break-it: one stolen backup admin

**The one control removed:** multi-user authorization (`resource-guard-mapping delete`, one command or one portal toggle).

The attacker is a test service principal with **Backup Contributor** on the server's resource group and only
**Reader** on the Resource Guard.

```powershell
./scripts/break-it.ps1 -Phase Setup
./scripts/break-it.ps1 -Phase Attack
./scripts/break-it.ps1 -Phase MuaOff
./scripts/break-it.ps1 -Phase Attack
./scripts/break-it.ps1 -Phase Restore
./scripts/verify.ps1
```

## What happened (live, 2026-12-30)
| Attack | MUA on | MUA off |
|---|---|---|
| Turn immutability off | refused (`BMSUserErrorResourceGuardOperationRequestIdListIsNullOrEmpty`) | allowed |
| Stop backup and delete the data | refused (`LinkedAuthorizationFailed` on the Resource Guard) | allowed: protection stops, data goes to **soft delete** |

The honest part: since Azure enforces soft delete on vaults, the recovery points are **not** destroyed at once.
They can be undeleted for 14 days (up to 180 if configured). The damage is that new backups stop, and a quiet
attacker has started a clock. MUA stops it at the first step.
