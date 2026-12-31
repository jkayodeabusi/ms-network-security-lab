# Break it: take the human off the trigger

One value changes, in `bicep/main.bicep`: `requireApproval` goes from `true` to `false`.

```powershell
scripts/deploy.ps1 -BreakIt
```

```powershell
scripts/send-incident.ps1 -Devices mri
```

```powershell
scripts/verify.ps1 -Expect Attack
```

No email arrives. The playbook isolates the MRI workstation on its own, and `verify.ps1` fails on two checks: clinical
devices no longer need approval, and the MRI workstation has stopped sending images.

Restore:

```powershell
scripts/release.ps1
```

```powershell
scripts/deploy.ps1
```

The ward PC check also fails in this run, because only the MRI signal was sent. It is expected.
