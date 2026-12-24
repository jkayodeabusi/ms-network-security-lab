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

**Run live on 2026-12-24, with exactly these results** ([evidence](evidence/break-it.txt)). The refusal took 66 seconds. It can take several
minutes: App Service waits up to 90 seconds per request and retries (facts S10).

**Open.** The setting is gone from the list, and the workflow that broke production is green:

![Environment variables: the ping path is there, the ping statuses setting is missing](guide/img/g9-setting-missing.png)
![panic-swap #1 is green, and its last lines say production /checkout answers 500](guide/img/g9-green-run.png)

**Restore.** The same workflow, the same broken build. App Service names the setting that stopped it:

![panic-swap #2: Cannot swap slots, the warm-up path returned 503 but the expected status code is 200](guide/img/g9-swap-refused.png)

The second error in that log ("ResourceNotFound") came from a clean-up command that a refused swap doesn't need. It has been removed.

**The alert was slower than the outage.** It fired about three minutes after the errors began, when production was already healthy:

![The 5xx chart: one spike of 69 errors](guide/img/g9-5xx-chart.png)
![Alert history: fired at 11:10 local time](guide/img/g9-alert-fired.png)

## Why it works

The default is generous: any HTTP response counts as warmed up (facts S4). That's fine for an app where answering at all means it's
healthy. It's wrong for one that can answer "I'm broken".

The pipeline's gate would've caught this too. But a gate in a workflow only protects the people who use that workflow. The setting on the
app protects it from **every** swap, whoever starts it.

## Restore order matters

Production first: swap the good build back. It's still in staging. Only then fix the setting, because changing it restarts the app.
