# T2·12: threat notes

| Threat | Example at Ellery Bay | Control in this lab | Left for later |
|---|---|---|---|
| **Information disclosure:** SQL injection | a "name" that returns every permit, protected addresses too | CodeQL, a query parameter, two tests | a database user that can't read protected rows at all |
| **Blind spot:** a library CodeQL doesn't know | `lookup()` from the old records system | our own query | retire the library |
| **Blind spot:** a language CodeQL doesn't read | `GRANT … TO PUBLIC` in a `.sql` file | our own checker, uploaded as SARIF | — |
| **False comfort:** the alert is gone, the hole isn't | the LDAP cleaner | the attack as a test | — |
| **Tampering:** the gate turned down | *Security alerts: None* | read the level back (`verify.ps1`) | the ruleset at organization level (T2·14) |
| **Repudiation:** "who closed this?" | a dismissal with no comment | a reason and a sentence | a second person: *Prevent direct alert dismissals* |
| **Elevation:** the scan job itself | a workflow with too many rights | `security-events: write`, only in the jobs that upload | T2·06 |

## AI-specific
- [AI defender] Copilot Autofix writes a draft. It can be wrong, and it can differ from one try to the next. It never merges.
- [AI defender] Agentic autofix opens the pull request by itself and checks its work with CodeQL's **default** queries. It can't confirm a fix for our
  own query. It uses AI credits. Off in this lab.
- [AI attack surface] The fix that "sounds right" is the risk: short, polite, and it closes the alert.
