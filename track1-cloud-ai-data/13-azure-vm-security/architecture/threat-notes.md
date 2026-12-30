# T1·13: threat notes

A short STRIDE pass on one server and its backups.

| Threat | Example | Control in this lab | Left for later |
|---|---|---|---|
| **Spoofing:** a stolen admin login | backup admin's password is bought | Resource Guard needs a second person's rights | phishing-resistant MFA (T1·01), PIM (T1·02) |
| **Tampering:** the boot chain | a bootkit | secure boot, vTPM, attestation | Defender for Servers alerts |
| **Repudiation** | "nobody changed the vault" | activity log records the operations | log alerts in Sentinel |
| **Information disclosure** | a copied disk or temp disk | encryption at host | customer-managed keys |
| **Denial of service:** ransomware | recovery points deleted | immutability, soft delete, multi-user authorization | lock immutability; restore tests |
| **Elevation of privilege** | backup admin gets a role on the guard | the lab attacker has only Reader on it | guard in another subscription or tenant |
| **Exposed management port** | password spraying on RDP | no public IP, Bastion | just-in-time access |

## AI-specific
- **[AI attack] Attack steps can be scripted faster.** The design does not depend on spotting them in time: the change is
  refused.

## Not covered
Arc, Defender for Servers, Windows LAPS and just-in-time access were not run. A restore of the server was not tested.
