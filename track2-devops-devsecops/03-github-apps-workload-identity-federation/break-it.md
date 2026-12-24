# T2·03 · Break it: line 4,812, twice

**The one change:** one setting on the organization.

```text
Org Settings > Personal access tokens > Settings > Tokens (classic)
   Allow access via personal access tokens (classic)   ⇄   Restrict access via personal access tokens (classic)
```

## Replay it

1. Make a **throwaway classic token**: your **Settings → Developer settings → Personal access tokens → Tokens (classic)**,
   scope `repo`, expires in 7 days.
2. In your own terminal (type it yourself; it isn't saved):

   ```powershell
   $env:T203_LEAKED_PAT = Read-Host 'token'
   ```
   ```powershell
   ./scripts/replay-leak.ps1 -Phase Allowed
   ```
3. Restrict classic tokens (guide G2), then:

   ```powershell
   ./scripts/replay-leak.ps1 -Phase Restricted
   ```

| Repo | It was made for | Classic allowed | Classic restricted |
|---|---|---|---|
| `larkfield-ledger` | yes | 200 | **403** |
| `larkfield-vault-notes` | **no** | **200** | **403** |

These are the results the docs predict (facts P1, P3). `verify.ps1` compares them with yours.

## Restore and clean up

Delete the token on the same page, clear the variable, and put the org setting back if you want it back:

```powershell
Remove-Item Env:T203_LEAKED_PAT
```

## Why it works

A classic token carries its owner's reach, not the job's. The restriction doesn't kill the token; it makes this org stop
accepting that **kind** of token. So replace first, then restrict.
