# Flow

```mermaid
flowchart LR
  S[Made-up signals] --> T[Response_CL] --> R[Analytics rule] --> I[Incident]
  I --> A[Automation rule] --> P[Playbook, managed identity]
  P --> G[Graph: revoke sessions]
  P -->|ordinary device| N[Deny rule on its NSG]
  P -->|clinical device| H{Person approves?}
  H -->|Isolate| N
  H -->|Leave, or no answer| C[Comment on incident]
```
