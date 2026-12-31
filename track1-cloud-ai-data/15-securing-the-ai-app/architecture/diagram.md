# T1·15 architecture

```mermaid
flowchart LR
  C[Signed-in customer] --> G[AI gateway: API Management]
  G -->|prompt check| S[Content Safety: Prompt Shields]
  G -->|token budget| T[llm-token-limit: 429]
  G -->|managed identity| M[Model, local auth off]
  M --- R[Guardrail: Jailbreak and Indirect Attack]
  G -->|get_bill| B[Billing lookup: caller only]
  M -.signals.-> D[Defender for AI Services]
```

The interactive version is [solution-report.html](solution-report.html).
