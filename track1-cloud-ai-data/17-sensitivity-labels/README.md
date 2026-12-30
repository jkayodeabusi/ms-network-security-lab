# T1·17 · Classifying Sensitive Data with Microsoft Purview Sensitivity Labels

**Custom, exact-match and fingerprint detection, sensitivity labels with usage rights, site labels, auto-labelling and the
file-share scanner, built as one solution.** Track 1 · Microsoft Cloud, AI and Data Security.

- [Click-through guide](guide/click-through.md) · [Break it](break-it.md)

**Status: partly run live on 2026-12-30** in a dev tenant: 14 PASS, 0 FAIL, broken (exactly 1 FAIL), then restored (0 FAIL).
Output in [evidence/live](evidence/live/). Auto-labelling is in simulation and has not labelled anything.

> **COST / LICENCE**
> - **Microsoft 365 E5** (or E5 Compliance), trial is fine. Run in a **dev or trial tenant**: labels are tenant-wide.
> - **Microsoft 365 Copilot** licence, only to watch Copilot refuse.
> - **OCR is billed** through Azure, per image and per PDF page. Off here.
> - **The scanner** needs a Windows computer and SQL Server Express. Optional.

## The problem

Brackenfold Pharma (fictional) shares a trial site with a contractor. The contractor asks Copilot to "summarise the Phase III
results", and gets a neat summary of results nobody has published. Copilot didn't break in. It read what the contractor could open.

So: **which files matter, how do we find them all, and what travels with the file when the site is shared too widely?**

## What hands off to what

| Step | Service | Its job here | Hands to |
|---|---|---|---|
| 1 | Custom sensitive info type | Finds text shaped like a patient number | A candidate to look up |
| 2 | Exact data match | Checks the candidate against our real, hashed list | A match we can trust |
| 3 | Document fingerprint | Knows our consent form, filled in or not | A second way to match |
| 4 | Sensitivity labels | Mark the page, lock the file, and leave out EXTRACT for contractors | A lock that travels |
| 5 | Label policy and site label | Gives people the labels, and keeps guests off the site | Labels people can use |
| 6 | Auto-labelling | Labels what people forgot, after a person reads the simulation | Labelled files |
| 7 | Trainable classifier, explorers | Finds formulation records with no pattern, and shows where it all is | The next review |
| 8 | Information Protection scanner | Reads the old file shares | Files safe to move |
| 9 | OCR, Defender for Cloud Apps | Scanned pages, and other clouds | |

## Run it

```powershell
# Create scripts/config.local.psd1 (git-ignored): TenantId, UpnSuffix, OperatorUpn
.\scripts\plant-company.ps1           # window 1 (Graph)
.\scripts\deploy.ps1 -WhatIf          # window 2 (Purview)
.\scripts\deploy.ps1
.\scripts\upload-patient-list.ps1
.\scripts\upload-files.ps1            # window 1, after the list is indexed
.\scripts\verify.ps1                  # window 2
```

## Not run yet

- **Exact data match has no patient list.** The EDM Upload Agent installer's signature did not validate on our test PC
  (its root certificate isn't trusted there), so we didn't run it. The schema and type exist.
- The pattern's text test (Microsoft's service couldn't find the new type yet), the simulation results, and the contractor's view of a locked file.
- The trainable classifier (our licences don't include it), the scanner, OCR, Defender for Cloud Apps and Copilot's refusal.
- The site label showing in the SharePoint admin center (Entra has it; SharePoint still showed none).
- Teardown: the lab was still deployed on 2026-12-30.
- The architecture report for this episode.

All names, numbers and results are made up.
