# Break it: hand SSH and RDP back to the team

The spoke's NSG already allows SSH (22) and RDP (3389) from anywhere. That is the team's mistake, and it has been there all along. The only thing stopping it is the security admin rule.

## The one-line diff (`scripts/config.local.psd1`)

```diff
- AdminPortAccess = 'Deny'
+ AdminPortAccess = 'Allow'
```

`Allow` means "let the NSG decide" (`bicep/modules/avnm.bicep`, rule `deny-ssh-rdp`).

## Run it

```powershell
.\scripts\deploy.ps1     # redeploys and commits the rule again
.\scripts\verify.ps1     # expect 4 FAIL: IP flow verify (22, 3389) and two real connections now OPEN
```

Nothing is exposed to the internet while it is broken: the VMs have no public IP. The test is app02 reaching app01 through the firewall.

## Put it back

Set `AdminPortAccess = 'Deny'`, run `deploy.ps1`, then `verify.ps1`. The four lines turn back to PASS. Rules arrive with a short delay, so wait a few minutes if one still fails.

## What this shows

The firewall allows these ports between spokes (a flat migration rule), and so does the NSG. One central rule was the only block. The plan's version ("remove the rule") is shown as `Deny` to `Allow`, because an ARM deployment doesn't delete a rule you leave out.
