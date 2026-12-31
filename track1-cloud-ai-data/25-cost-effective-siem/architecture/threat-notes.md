# T1·25: threat notes

A short STRIDE pass on a log pipeline.

| Threat | Example at Fernleigh | Control in this lab | Left for later |
|---|---|---|---|
| Spoofing: fake log lines | a host on the network sends CEF to the forwarder | the forwarder has no inbound port from the internet | restrict sources to known appliances |
| Tampering: logging is changed | someone narrows the collection rule | Azure Activity records the change | an analytics rule on that change (T1·26) |
| Repudiation | "we never saw that traffic" | two years of every line | immutable retention, not covered here |
| Information disclosure | firewall logs show internal addresses | Sentinel Reader is the only role granted | table-level access |
| Denial of service: log flood | an attacker fills the daily cap, then acts | the cap alert | per-source limits; the lake table is outside the cap |
| Elevation of privilege | an agent with more than read access | the MCP beat needs Security Reader only; it was not run | — |

## AI-specific
An agent that queries logs reads text an attacker can write, such as a URL or a user name. Treat its answer as a
suggestion, give it read access only, and let a person act.
