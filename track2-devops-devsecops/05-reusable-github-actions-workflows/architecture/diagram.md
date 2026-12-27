# T2·05 · Building Reusable GitHub Actions Workflows for 200 Repositories: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/05-reusable-github-actions-workflows/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: built and checked offline on 2026-12-16 ([evidence](../evidence/offline-checks.txt)). **Not run in a test
> org yet.**

```mermaid
flowchart LR
  dev["Service team<br/>push · PR · nightly · dispatch"]
  ai["Copilot Chat draft<br/>[AI workload]"]
  api["① drift-report.ps1<br/>REST contents API"]
  log["⑦ Run log<br/>'Set up job'"]

  subgraph ORG["Test org (stands in for Brightwell's 200 repos)"]
    subgraph PLAT["platform-workflows · tag v1  (trust: platform team only)"]
      wf["② build-service.yml<br/>on: workflow_call<br/>permissions: contents: read"]
      matrix["④ test job<br/>matrix: node-versions<br/>anchors &build-env"]
      build["⑤ build job · needs: test<br/>cache · artifact · GITHUB_OUTPUT"]
      comp["⑥ setup-and-test<br/>composite action"]
      sum["⑦ job summary<br/>ImageOS · ImageVersion"]
    end
    subgraph SVC["service repos  (trust: each team)"]
      orders["⑧ orders-api<br/>uses …@v1"]
      payments["⑧ payments-api<br/>uses …@v1 · 3 Node versions"]
      legacy["legacy-cart<br/>pasted copy · manual-only"]
    end
    subgraph DOT[".github repo"]
      tpl["⑨ workflow template<br/>service-ci.yml + properties"]
    end
    runner["GitHub-hosted runner<br/>ubuntu-24.04 (pinned)"]
  end

  subgraph ADO["Azure DevOps · same design (run live 2026-12-27)"]
    adoc["⑪ azure-pipelines.yml<br/>extends …@refs/tags/v1"]
    adot["extends template<br/>typed parameters"]
    vg["variable group<br/>brightwell-build"]
    kv["Key Vault (FF03)"]
  end

  dev --> orders & payments
  orders -- "uses @v1 · secrets: inherit" --> wf
  payments -- "uses @v1" --> wf
  wf --> matrix --> build
  matrix -. "uses" .-> comp
  wf -- "runs-on" --> runner
  build -- "output: artifact-name" --> orders
  runner -- "image facts" --> sum
  api -. "reads every workflow file" .-> legacy
  log -. "which image?" .-> runner
  tpl -. "repo 201 starts as a caller" .-> SVC
  ai -. "draft → human review" .-> dev
  adoc --> adot --> vg --> kv
```

## Trust boundaries

| Boundary | Who can change it | Why it matters |
|---|---|---|
| `platform-workflows` | the platform team (branch protection + CODEOWNERS on `main`; tags cut by them) | every caller runs this code with its own token and secrets |
| Release tag `v1` | the platform team | the contract callers depend on; a moved tag changes 200 pipelines at once (pin a SHA where that risk matters) |
| Each service repo | that service's team | they can only **lower** the token permissions the reusable workflow asks for, never raise them (facts A10) |
| `.github` templates | org owners | what every new repo starts from |
| GitHub-hosted runner | GitHub | a fresh VM per job; the **label** you pick decides the image |

## Step numbers

①–⑪ match the script steps, the [guide](../guide/click-through.md) anchors and the video's chips. See the
[README](../README.md#steps-the-same-numbers-in-the-scripts-the-guide-and-the-video-chips).
