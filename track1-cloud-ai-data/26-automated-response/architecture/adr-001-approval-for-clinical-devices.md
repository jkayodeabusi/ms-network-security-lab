# ADR 001 · Clinical devices need a person; everything else is automatic

**Context.** A playbook can contain a device in seconds. Some devices are part of patient care, and cutting one off
during a scan has a cost of its own.

**Decision.** The playbook revokes sessions and isolates ordinary devices at once. For devices on the clinical list it
emails a named person and waits up to one hour. Silence or an error leaves the device connected.

**Consequences.** An attacker on a clinical device keeps the network until someone answers. The clinical list has to be
maintained. The approver needs a rota, not one inbox.

**Rejected.** Isolate everything automatically (the break-it shows the cost). Ask for everything (slow where nothing is
at risk).
