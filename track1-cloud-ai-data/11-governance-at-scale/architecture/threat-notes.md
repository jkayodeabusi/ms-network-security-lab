# Threat notes

| Threat | Control | What is left open |
|---|---|---|
| Public storage created | Deny rule | Accounts that already exist: audit and remediation only |
| Resources in an unapproved region | Allowed locations | Global resources are not covered |
| An unapproved AI model | Custom deny on model name | Checks the name, not the publisher or version; model router not covered |
| SQL with no audit trail | deployIfNotExists | Runs after creation, so there is a short gap |
| A permanent exception | Exemption with `expiresOn` | Someone can create a new one; review them monthly |
| Someone moves the subscription or edits the assignment | Role-based access on the management group | Owners can still do both |
