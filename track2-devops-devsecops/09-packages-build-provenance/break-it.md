# T2·09 · Break it: one line in `.npmrc`

**The one change:** a developer gets a 404 for a package that an assistant suggested, and "fixes" it.

```diff
  @orrin:registry=https://pkgs.dev.azure.com/<org>/_packaging/orrin-packages@Release/npm/registry/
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

**Run live on 2026-12-24** (`evidence/live/suggestion-and-break-it.txt`).

**Our first try failed, and it's worth knowing why.** `.npmrc` had only the `registry=` line. We changed it, and still got a 404. Not for the
suggestion: npm was looking for our own `@orrin/dose-units` on the public registry. The build was saved by an accident, not by a control.
Most real projects have a second line that sends `@company/…` packages to the feed. With that line, nothing breaks, and the stranger walks in.

**And if you skip the approved list?** The same build asked the whole feed for `left-pad`, where npmjs is an upstream. As a Feed Reader it was
refused. So the view and the role are two locks, not one.

## Why it works

Every control on the feed protects the people who use the feed. This line decides whether the build uses it at all.

## What closes it for good

1. `.npmrc` and `package-lock.json` have an owner in `CODEOWNERS`, and a ruleset requires that review (T2·02).
2. Build runners can only reach the feed: private networking (T2·06, T2·10) or an egress rule.
3. The trusted build passes its own registry address, so a product repo can't choose. That's a good exercise: add `--registry` to `npm ci`
   in `trusted-build.yml` and release `v1.1.0`.
