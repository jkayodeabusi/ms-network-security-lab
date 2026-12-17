# T2·06 · Hardening GitHub Actions Runners and Workflows Against Supply Chain Attacks: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/06-hardening-github-actions/architecture/solution-report.html). Pick a path or a phase, or play the story.

> Status: built and checked offline on 2026-12-16 ([evidence](../evidence/)). **Not run in a test org yet.**

```mermaid
flowchart LR
  attacker["Attacker<br/>moves a tag · opens a fork PR · files an issue"]
  subgraph ORG["Test org · org Actions policy"]
    pol["② Allowed actions: selected + ! block<br/>SHA pinning required<br/>④ Require lockfile policy<br/>⑤ token default read · ⑥ fork approval · ⑨ self-hosted none"]
    subgraph ACT["setup-tool (the action we own)"]
      v1["tag v1"]
    end
    subgraph SDK["quillstack-sdk"]
      lock["③ actions.lock<br/>setup-tool + nested setup-node"]
      tool["tool.yml · uses setup-tool@v1"]
    end
    legacy["quillstack-legacy<br/>same caller, no lock"]
    subgraph FIX["quillstack-fixed"]
      build["⑤ build: per-job permissions<br/>release env waits for a reviewer"]
      prci["⑥ pr-ci: pull_request"]
      tri["⑦ issue-triage: title via env"]
      propose["⑧ ai-triage propose<br/>no token"]
      apply["⑧ apply: issues write<br/>allowlist only"]
    end
    vuln["quillstack-vulnerable (private)<br/>write-all · pull_request_target · title in script · agent with token"]
    runner["GitHub-hosted runner<br/>fresh VM per job"]
  end
  subgraph AZ["Azure (optional, ⑨ bicep, off by default)"]
    vnet["VNet · subnet delegated to GitHub.Network<br/>NSG: 443 out only"]
  end

  attacker -. "⑩ moves v1" .-> v1
  tool --> v1
  lock -- "locked commit runs" --> tool
  legacy -- "runs whatever v1 is" --> v1
  pol -- "blocks unpinned / unlocked" --> legacy
  attacker -. "fork PR" .-> prci
  attacker -. "issue title / body" .-> tri
  attacker -. "issue body" .-> propose
  propose -- "label (output only)" --> apply
  build --> runner
  runner -. "larger runners, private networking" .-> vnet
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| Third-party action repo → your workflow | code, by tag | lockfile (locked commit), SHA pinning, allow/block list |
| Fork / issue author → your workflow | code (fork PR), text (title, body) | `pull_request`, approval for outsiders, env-var for text, no token in the agent job |
| Job → token and secrets | write access, deploy secrets | read by default, per-job `permissions:`, environment with a reviewer |
| Runner → your network | anything the job can reach | hosted runners; self-hosted only for named private repos; private networking into a delegated subnet |
