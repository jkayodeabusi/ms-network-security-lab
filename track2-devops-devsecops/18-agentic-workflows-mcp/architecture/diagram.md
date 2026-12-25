# T2·18 · Safe AI automation: architecture

**Interactive version:** [open the solution report](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/18-agentic-workflows-mcp/architecture/solution-report.html). Pick a path, or play the story.

> Status: **run live on 2026-12-25 (UTC)** with a stand-in for the AI, 14 PASS ([evidence](../evidence/)). A real agentic workflow wasn't run.

```mermaid
flowchart LR
  rep["report 3<br/>old code opens the door"]
  subgraph R["Reads, can't write"]
    ai["③ think: the AI<br/>(here: a stand-in)"]
    mcp["④ MCP servers<br/>read-only, one toolset"]
  end
  subgraph W["Writes, sees only wishes"]
    gate["① safe outputs<br/>labels, one comment"]
    act["③ act"]
  end
  person["needs-human:<br/>a person"]
  wi["⑥ work item<br/>Azure Boards"]
  pr["⑥ pull request<br/>Fixes #3 · AB#1"]
  prod["⑥ production"]
  flow["⑥ flow report"]

  rep --> ai
  ai -. "④ tools" .-> mcp
  ai -- "wishes" --> gate --> act --> rep
  gate -- "refused" --> person
  ai == "⑤ issues: write: closed" ==> rep
  person --> wi --> pr --> prod --> flow
```

## Trust boundaries

| Boundary | What crosses it | Control |
|---|---|---|
| A customer's text → the AI | an order that looks like a log | assume it gets in |
| The AI → the repo | wishes | `issues: read`, then `safe-outputs` |
| The AI → its tools | reading and writing | read-only MCP, one toolset |
| A refused wish → people | a signal | `needs-human` |
| A report → production | the reason for a change | `Fixes #3`, `AB#1`, the flow report |
