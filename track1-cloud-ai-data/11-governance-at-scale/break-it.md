# Break-it: the policy left in Audit

Everything is deployed. One line differs: the landing zone effect stays `Audit`.

```diff
- effect: { value: 'Deny' }
+ effect: { value: 'Audit' }
```

1. `.\scripts\deploy.ps1 -BreakIt`
2. Wait 15 minutes.
3. `.\scripts\try-bad.ps1` : the three requests should now say ALLOWED. The script deletes what got through.
4. `.\scripts\verify.ps1` : Step 6 shows FAIL.

**Restore:** `.\scripts\deploy.ps1`, wait 15 minutes, run `try-bad.ps1` (three DENIED) and `verify.ps1` (PASS).
