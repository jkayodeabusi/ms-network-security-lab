# T2·07 · Break it: one star

**The one change:** a second credential on the deploy identity, written by someone who was tired of adding repos.

```diff
  issuer:  https://token.actions.githubusercontent.com
- subject: repo:<org>@<org-id>/fernmoor-claims-assistant@<repo-id>:environment:production
+ claims['sub'] matches 'repo:<org>@<org-id>/*' and claims['repository_owner_id'] eq '<org-id>'
```

A normal federated credential can't hold a wildcard. This one is a **flexible** federated credential, a preview (facts E5).

## Replay it

```powershell
./scripts/break-it.ps1 -Phase Open       # adds the credential, then runs the same attack from fernmoor-playground
./scripts/break-it.ps1 -Phase Restore    # removes it, then runs the attack again
```

| Run | One repo, one environment | The whole org |
|---|---|---|
| `attack-other-repo.yml` in `fernmoor-playground` | `AADSTS700213`, refused | **signed in to production** |
| `attack-no-environment.yml` in the right repo | `AADSTS700213`, refused | would also get in (from the model) |

**Run live on 2026-12-24:** the other repo got in on the first try, and was refused again on the first try after the restore. Azure can take a few minutes to notice each change, so the
script keeps trying for a while.

## Why it works

There are two locks. GitHub's gate belongs to **one repo's** environment. Another repo that names `production` gets a new, empty
environment with no rules. So the only thing that kept the playground out was the repo in the subject, and the star removed it.
The gate on the real repo is still perfect. The attacker isn't using that repo.

## When is a star fine?

Across branches of **one** repo, for a test identity. Never where the repository goes, and never on production. If you run out of
the 20 credentials per identity, make another identity: it's free, and each one can do less.
