# T1·08 break-it: take the lock-down off the origin

Two one-line changes in `scripts/config.psd1` (or `config.local.psd1`), one at a time. Only your own lab is targeted.

| Stage | The line | Redeploy | Then run | What you should see |
|---|---|---|---|---|
| 0 · healthy | none | | `.\attack.ps1 -Direct` | every request HTTP 403 |
| 1 · public endpoint back | `LockOrigin = $false` | `.\deploy.ps1 -OriginOnly` | `.\attack.ps1 -Direct`, `.\verify.ps1` | still 403: the second lock (Step 5) holds. One FAIL |
| 2 · second lock off too | `OriginRules = $false` | `.\deploy.ps1 -OriginOnly` | the same two | HTTP 401: every sign-in attempt reaches the app. The WAF never saw it. Four FAILs |
| 3 · restore | both back to `$true` | `.\deploy.ps1 -OriginOnly` | the same two | 403 again, 0 FAIL |

Compare stage 2 with `.\attack.ps1` (through Front Door), where the same traffic is rate limited.

The live run on 2026-12-30 gave these results: all 403 and one FAIL at stage 1, all 401 and four FAILs at stage 2, then
all 403 and 0 FAIL after the restore. Output: `evidence/live/05` to `11`.
