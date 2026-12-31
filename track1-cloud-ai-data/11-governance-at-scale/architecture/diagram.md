# Diagram

```mermaid
flowchart TB
  MG[t111-ravensworth: initiative, AUDIT] --> LZ[t111-landingzones] --> C[t111-corp] --> S[Test subscription]
  S --> RG[rg-t111-landing: same initiative, DENY + modify + deployIfNotExists]
  RG --> R[Storage · SQL · AI account · Log Analytics]
```

Interactive version: [solution-report.html](solution-report.html).
