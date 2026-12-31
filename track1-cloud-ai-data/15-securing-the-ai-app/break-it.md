# Break-it: a key that walks around the gateway

Everything in the gateway (screening, token budget, the record of who called) only applies to calls that go **through** it.

**The one-line change** in `scripts/config.local.psd1`:

```powershell
AllowLocalAuth = $true
```

1. `.\scripts\deploy.ps1`
2. `.\scripts\attack.ps1 -Label breakit` : the last line says `WORKS, the gateway is bypassed`.
3. `.\scripts\verify.ps1` : both Step 3 rules say FAIL.

**Restore:** remove the line, run `.\scripts\deploy.ps1`, then `.\scripts\verify.ps1`. Step 3 is back to PASS.

What still protects the direct call: the guardrail on the deployment (step 4), because it travels with the model. What's lost: the per-customer token budget and knowing which customer called.

The script reads the key only to prove the point and never prints or saves it.
