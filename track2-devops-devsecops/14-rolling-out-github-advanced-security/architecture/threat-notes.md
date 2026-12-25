# T2·14: threat notes

| Threat | Example at Brackenfold Hotels | Control in this lab | Left for later |
|---|---|---|---|
| **Alerts closed to make a number look good** | a helper closes four high alerts in one minute | Prevent direct alert dismissals; the dismissed-alert report | somebody who answers the requests within a day |
| **A repo opts out** | an admin turns push protection off | the enforced configuration (HTTP 422) | an enterprise configuration, which binds org owners too |
| **A repo nobody knows about** | a new or a transferred repo | the census | make the configuration the default for new repos. Transferred ones don't get it |
| **The same hole again** | a new page, the old mistake | the gate for new alerts | the class explained in onboarding |
| **A hole the scanner doesn't see** | `searchParams`, and no alert | our own test asks over HTTP | custom queries (T2·12), a pen test |
| **Security team with too much power** | everybody in security is an org owner | the security manager role | a review of who's in the team |
| **Scanning stops quietly** | Actions switched off in a repo | not in this lab | watch the configuration status and the last scan date |

## AI-specific
- [AI defender] Copilot Autofix wrote four drafts. All four closed the hole, two satisfied CodeQL. It proposes. A test, a scanner and a person decide.
- [AI defender] In a campaign with 14 batches, the tired reviewer is the weak point, not the model. 25 at a time.
- [AI workload] An agent with write access can dismiss alerts like a person. The dismissal rule treats both the same.
