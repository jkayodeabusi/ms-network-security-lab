# T2·05 · AI beat: review the draft  [AI workload]

The episode asks Copilot Chat for a caller workflow for a new service, then reviews it. This folder holds:

- `example-draft.yml`: an **illustrative** draft showing the two problems the review must catch. It was written for
  this lab, not generated, so it is not evidence of what any AI produces.
- `copilot-draft.yml` (you add it): the **real** draft from your recording session. Paste the prompt below into
  Copilot Chat, save the answer here unchanged, and review *that* on camera. If the real draft doesn't contain one of
  the problems, say so on camera and show the example instead. Never edit the real draft to make the point.

## Prompt used

> Write a GitHub Actions workflow for a Node.js service called inventory-api that runs tests on push and pull
> request, builds it, and uploads the build output.

## Review checklist (the same one a human reviewer uses)

| Check | Why | Fix |
|---|---|---|
| `permissions:` is not `write-all` and not missing | the token gets more than the job needs | `contents: read` at the top; widen per job only where needed |
| Every third-party `uses:` is pinned (SHA, or onboarded to `actions.lock`) | a branch or tag can change under you (T2·06) | pin, or lock with `gh actions-lock` |
| It **calls** the platform reusable workflow instead of pasting a pipeline | a pasted pipeline is drift #38 | replace the jobs with one `uses: <org>/platform-workflows/...@v1` |
| `runs-on` is a pinned image, not `-latest` | the image moves (facts A3) | pass `runner-label` only if production differs |
| No `${{ github.event.* }}` inside `run:` | script injection (T2·06) | pass it through `env:` |
