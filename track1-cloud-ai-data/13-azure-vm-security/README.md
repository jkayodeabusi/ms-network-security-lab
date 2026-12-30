# T1·13 · Securing Azure VMs with Bastion, Defender for Servers and Immutable Backups

> **COST:** bills while it exists: one Standard_D2als_v6 Windows VM and its disk, a NAT gateway and its public IP,
> Azure Backup for one VM. Bastion Developer is free. Run `teardown.ps1` the same day.
> **PAID, off by default:** `EnableJit` turns on Defender for Servers Plan 2 for the **whole subscription**.
> **Status: run live on 2026-12-30 without the paid plan. Verify and break-it passed. No portal screenshots yet.**

## The story
A law firm has 120 Windows and Linux servers in Azure, its own office and an inherited AWS account. Ransomware
crews get in through an exposed remote-desktop port and go for the backups before they encrypt anything.
The lab builds one of those servers the right way, then hands an attacker the backup admin's rights.

## What each piece does
| Step | Service | Its job | What it stops | Hands on |
|---|---|---|---|---|
| 1 | NSG, no public IP | no way in from the internet | password spraying on RDP | a private-only server |
| 2 | Azure Bastion (Developer) | RDP in the browser | the public RDP port | the sign-in path |
| 3 | Trusted launch, encryption at host, baseline audit | protect boot, disks and settings | bootkits, unencrypted temp disk | boot and drift signals |
| 4 | Azure Backup, immutable vault, soft delete | keep recovery points | early deletion | something to restore |
| 5 | Resource Guard (multi-user authorization) | a second key for destructive changes | one stolen admin account | an approval step |
| 6 | Just-in-time VM access (paid) | RDP opens only on request | a standing open port | an audited request |

Taught in the video, not built here: Azure Arc (no on-premises or AWS server in this lab) and Windows LAPS
(needs a tenant-wide setting and an Entra-joined server).

## Architecture pack
`architecture/`: solution report (Markdown and interactive HTML), diagram, decision record, threat notes.

## Run it
Put your subscription ID in `scripts/config.local.psd1`, sign in with `az login`, then:

```powershell
./scripts/deploy.ps1 -WhatIf
./scripts/deploy.ps1
./scripts/verify.ps1
```

Then `break-it.md`, and `./scripts/teardown.ps1`. Portal path: `guide/click-through.md`.
Roles: Owner on a test subscription; creating the test attacker also needs the right to register applications.

## Why immutability is left unlocked
A locked vault cannot be unlocked, and it cannot be deleted until retention ends. In production, lock it.
This lab ships no switch that locks it.

## Reproduce it
`deploy.ps1`, `verify.ps1`, the `break-it.ps1` phases in `break-it.md`, then `teardown.ps1`. Allow about an hour for
the first backup. The exported settings and job records from our run are in `evidence/live/`.

## What the live run showed (2026-12-30, `evidence/live/`)
- Verify: 0 FAIL, step 6 skipped. The first backup took 46 minutes.
- Windows baseline audit: **NonCompliant**. It only reports; nothing was changed on the server.
- Break-it: with multi-user authorization on, both attacks were refused. With it off, both were allowed: protection
  stopped and the data went to soft delete with about 14 days left. Restore brought verify back to 0 FAIL.
- Quota: the subscription had none for the B-series size first chosen, so the lab uses `Standard_D2als_v6`.
- Azure Backup keeps its snapshots in `AzureBackupRG_<region>_1`. The first teardown left them there; `teardown.ps1`
  now removes them. **Torn down 2026-12-30** (`evidence/live/09-teardown-readback.txt`). Soft-deleted backup data and
  the vault stay, free, for 14 days. The encryption-at-host registration stays on (free).

## Not run
Just-in-time access (paid plan off), the Bastion sign-in, portal screenshots, the portal path in the guide.
