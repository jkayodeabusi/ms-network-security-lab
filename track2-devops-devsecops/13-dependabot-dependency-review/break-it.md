# T2·13 · Break it: "Just make it less noisy"

**The one change:** one line at the end of the gate's own rules file.

```diff
  allow-dependencies-licenses:
    ...
+ warn-only: true                            # "just for this week"
```

## Replay it

```powershell
./scripts/break-it.ps1 -Phase Open       # the line goes in, then the package with the critical hole
./scripts/break-it.ps1 -Phase Restore    # both go out, the same pull request is refused
```

| | Right rules | `warn-only: true` | Restored |
|---|---|---|---|
| The ruleset | active | **still active** | active |
| The check | required | **still required** | required |
| Its colour | red | **green** | red |
| CVE-2024-21534 (critical) | refused | **merged** | refused |

**Run live on 2026-12-24, twice, with the same result** ([log](evidence/live/break-it-and-verify.txt)). Look at the picture: the check is green, and its own report
says "critical".

![One line added to the rules](guide/img/g7-one-line.png)
![A green check with a critical finding in its report](guide/img/g7-green.png)

## Why it works

The ruleset asks one question: *is the check green?* It never asks what the check found. With `warn-only`, the action writes the critical hole into its
report, and then says "success". Nobody opens the report of a green check.

In T2·12 the check was red, and nobody had made it required. Here it's required, and it can't turn red.

## What closes it for good

1. No `warn-only` on `main`. Need an exception? Name **one** advisory (`allow-ghsas`) with a reason and a date.
2. Give `.github/dependency-review.yml` an owner in CODEOWNERS (T2·02), or keep the rules in another repo and point `config-file` there.
3. Test your gate. Once a month, offer it something bad. If it says yes, you want to be the one who found out.
