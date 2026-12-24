# T2·03 · Break it: line 4,812, twice

**The one change:** one setting on the organization.

```text
Org Settings > Personal access tokens > Settings > Tokens (classic)
   Allow access via personal access tokens (classic)   ⇄   Restrict access via personal access tokens (classic)
```

## Replay it

1. Make a **throwaway classic token**: your **Settings → Developer settings → Personal access tokens → Tokens (classic)**,
   scope `repo`, expires in 7 days.
2. With classic tokens still allowed in the org, run this in your own terminal. It asks for the token, hidden:

   ```powershell
   ./scripts/replay-leak.ps1
   ```
3. When the script waits, restrict classic tokens (guide G2), save, and press Enter.

| Repo | It was made for | Classic allowed | Classic restricted |
|---|---|---|---|
| `larkfield-ledger` | yes | 200 | **403** |
| `larkfield-vault-notes` | **no** | **200** | **403** |

Run live on 2026-12-24 with these results ([evidence](evidence/README.md)). `verify.ps1` compares them with yours.

## Restore and clean up

Delete the token on the same page, and put the org setting back if you want it back.

## Why it works

A classic token carries its owner's reach, not the job's. The restriction doesn't kill the token; it makes this org stop
accepting that **kind** of token. So replace first, then restrict.
