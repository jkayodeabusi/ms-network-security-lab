# Break it: disconnect one account

**Not yet run live.**

The control removed is the AWS connector for the web server's account. The other account stays connected, so the environment page still looks healthy.

```
.\scripts\break-it.ps1 -WhatIf
.\scripts\break-it.ps1
.\scripts\attack.ps1 -Label broken      # expect OPEN
.\scripts\verify.ps1                    # expect FAIL on "the web AWS account is connected"
```

What should follow, to be confirmed live: the server leaves the security graph and the attack path leaves the list. Microsoft says a resolved path can take up to 24 h to go, so plan two sittings. The point to show is that **the key still works while the dashboard goes quiet**.

Restore:

```
.\scripts\break-it.ps1 -Restore
.\scripts\verify.ps1
```

Restore re-creates the connector from the saved copy in `state/`. The AWS roles from guide step 3 are still there, so no new CloudFormation run should be needed (to be confirmed live).
