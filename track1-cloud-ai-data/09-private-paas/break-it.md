# T1·09 break-it · The private endpoint exists, the DNS link doesn't

## Break (fails closed)
`.\scripts\break-it.ps1` deletes one thing: the link between `privatelink.blob.core.windows.net` and the company
network. Portal: **Private DNS zones** → the blob zone → **DNS Management** → **Virtual Network Links** → delete `link-company`.

Wait a minute, then `.\scripts\proof.ps1`: the blob name now resolves to a **public** address from inside the network,
and the read fails with HTTP 403, because public access is off. `verify.ps1` shows 3 FAIL on step 3.

![DNS link deleted: the blob name resolves public and the read fails](guide/img/t1-09-breakit-closed.png)

## Break (worse: it succeeds)
`.\scripts\break-it.ps1 -ReopenStorage` also turns storage public access back on and takes the account out of the
perimeter. The read returns HTTP 200 again, over the public path, with the private endpoint still sitting there looking
fine. Only the address gives it away (`verify.ps1`: 4 FAIL).

![Public access reopened: the read succeeds over the public path](guide/img/t1-09-breakit-succeeds.png)

## Restore
`.\scripts\deploy.ps1`, wait a minute, then `.\scripts\verify.ps1`.

Run live on 2026-12-30: `evidence/live/09` to `16`.
