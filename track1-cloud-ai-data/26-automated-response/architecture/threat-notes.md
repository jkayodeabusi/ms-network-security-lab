# Threat notes

- **A forged alert aims the playbook.** Anyone who can write to the signal table can name an account or a device. The
  playbook acts only on accounts in `allowedUsers` and devices in `deviceNsgs`; the image server is in neither list.
- **The Graph permission is tenant-wide.** `User.RevokeSessions.All` lets the identity revoke any user's sessions. The
  allow list lives in the workflow, so anyone who can edit the Logic App can remove it. Limit who can.
- **The approval mailbox is a target.** Whoever controls it controls containment of clinical devices.
- **Revoking sessions is not a password reset.** A stolen password still works until it is changed.
- **A deny rule is not endpoint isolation.** Open connections can survive it and the process keeps running.
- **A rule that fires twice acts twice.** The first live run made two incidents per signal and two approval emails.
  Make actions safe to repeat, and check the rule's time window.
- **Sentinel's permission is per resource group.** Any automation rule can run any playbook in it.
