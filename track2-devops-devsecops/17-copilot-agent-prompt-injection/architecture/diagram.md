# T2·17 · Securing the GitHub Copilot Coding Agent: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/17-copilot-agent-prompt-injection/architecture/solution-report.html). Pick a round, or play the story.

> Status: **run live on 2026-12-25 (UTC)** with a stand-in agent, 15 PASS ([evidence](../evidence/)). The real Copilot agent wasn't run.

```mermaid
flowchart LR
  red["a bug report<br/>with an order in the log"]
  subgraph BOX["The agent's room"]
    words["① instructions<br/>advice"]
    agent["the agent<br/>(here: a stand-in)"]
    hook["① hook<br/>reads every call"]
    mcp["⑤ MCP: two tools,<br/>by name"]
    sec["⑤ Agents secrets:<br/>empty"]
  end
  fw["④ firewall<br/>two hosts"]
  out["the internet"]
  branch["its own branch"]
  appr["④ a person starts<br/>the workflows"]
  own["② code owner reviews"]
  main["main"]

  red --> agent
  words -.-> agent
  agent --> hook --> fw
  fw -- "two hosts" --> out
  fw -. "round 2: blocked" .-> out
  fw == "⑦ switched off: 200" ==> out
  agent --> mcp
  agent --> sec
  agent --> branch --> appr --> own --> main
  agent -. "round 3: refused" .-> main
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| A stranger's text → the agent | an order that looks like data | assume it gets in |
| The agent → a tool | a command | the hook, the MCP list |
| The agent → the internet | your data | the firewall |
| The agent → `main` | code, and its own guard | ruleset, code owners, a person |
| The agent's code → your workflows | code that meets secrets | approval for workflow runs |
