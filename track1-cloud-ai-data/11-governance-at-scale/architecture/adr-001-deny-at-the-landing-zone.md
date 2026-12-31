# ADR 001 · Audit at the top, Deny at the landing zone

**Decision:** one initiative, assigned twice: Audit at the top management group, Deny on the landing zone resource group.

**Why:** Deny at the top would block teams before anyone has seen what breaks. Audit alone stops nothing (the break-it).

**Cost of it:** Deny has to be widened on purpose, group by group. Until then, drift outside the landing zone is only reported.

**Also decided:** a custom rule on the model name does the refusing for AI deployments, because the built-in
approved-models rule did not refuse Azure CLI deployments in our 2026-12-30 test.
