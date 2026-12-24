# T2·08 · Break it: one app setting

**The one change:** somebody tidies the app settings, and one line looks unused.

```diff
  WEBSITE_SWAP_WARMUP_PING_PATH     = /ready
- WEBSITE_SWAP_WARMUP_PING_STATUSES = 200
```

Then someone in a hurry runs `panic-swap.yml`: deploy a (broken) build to staging and swap, with no gate.

## Replay it

```powershell
./scripts/break-it.ps1 -Phase Open       # removes the setting, runs the panic swap. Checkout answers 500
./scripts/break-it.ps1 -Phase Restore    # swaps the good build back, restores the setting, runs the same swap again
```

| | Setting in place | Setting removed |
|---|---|---|
| What `/ready` answers | 503 | 503 |
| What App Service decides | not a good answer, stop | **an answer, so it's warm** |
| The swap | refused | **succeeds, and it's green** |
| Customers | notice nothing | get a 500 |

**These are the expected results. They haven't been run live yet.** A refused swap can take several minutes: App Service waits up to 90
seconds per request and retries (facts S10).

## Why it works

The default is generous: any HTTP response counts as warmed up (facts S4). That's fine for an app where answering at all means it's
healthy. It's wrong for one that can answer "I'm broken".

The pipeline's gate would've caught this too. But a gate in a workflow only protects the people who use that workflow. The setting on the
app protects it from **every** swap, whoever starts it.

## Restore order matters

Production first: swap the good build back. It's still in staging. Only then fix the setting, because changing it restarts the app.
