# T1·13: architecture

Dashed boxes were designed and not run.

```mermaid
flowchart LR
  admin([Server admin]) -->|browser| bastion[Azure Bastion Developer]
  internet([Internet]) -. blocked .-> nsg{{NSG, no public IP}}
  subgraph work[Server resource group]
    bastion -->|private RDP| vm[File server: trusted launch, encryption at host]
    nsg --- vm
    mc[Machine Configuration audit] --> vm
    vm -->|backup| vault[(Recovery Services vault: immutable, soft delete)]
  end
  subgraph guardrg[Guard resource group: the trust boundary]
    guard[Resource Guard]
  end
  guard -->|gates destructive changes| vault
  owner([Security owner]) --> guard
  attacker([Stolen backup admin]) -. refused .-> vault
  jit[Just-in-time access] -.-> vm
  arc[Arc and Defender for Servers: office and AWS] -.-> mc
  classDef notrun stroke-dasharray: 5 4
  class jit,arc notrun
```
