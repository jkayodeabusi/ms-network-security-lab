# T2·09 · Break it: one line in `.npmrc`

**The one change:** a developer gets a 404 for a package that an assistant suggested, and "fixes" it.

```diff
- registry=https://pkgs.dev.azure.com/<org>/_packaging/orrin-packages@Release/npm/registry/
+ registry=https://registry.npmjs.org/
```

## Replay it

```powershell
./scripts/break-it.ps1 -Phase Open       # changes the line, then runs ai-suggestion.yml
./scripts/break-it.ps1 -Phase Restore    # puts it back and runs it again
```

| | Before | Line changed | Restored |
|---|---|---|---|
| Feed, view, Reader role | correct | **still correct** | correct |
| The suggested package | refused, 404 | **installed** | refused, 404 |

**These are the expected results. They haven't been run live yet.** npm's side of it is tested locally (`evidence/npm-behaviour.txt`).

## Why it works

Every control on the feed protects the people who use the feed. This line decides whether the build uses it at all.

## What closes it for good

1. `.npmrc` and `package-lock.json` have an owner in `CODEOWNERS`, and a ruleset requires that review (T2·02).
2. Build runners can only reach the feed: private networking (T2·06, T2·10) or an egress rule.
3. The trusted build passes its own registry address, so a product repo can't choose. That's a good exercise: add `--registry` to `npm ci`
   in `trusted-build.yml` and release `v1.1.0`.
