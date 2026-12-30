# T1·13 · Securing Azure VMs with Bastion, Defender for Servers and Immutable Backups

**Solution report** · status: **run live on 2026-12-30 without Defender for Servers, then torn down.**

| | |
|---|---|
| **Company** | Pemberton Hale, a law firm (fictional) |
| **Who asks** | The partner who runs IT: "If someone gets one of our admin passwords, what do we still have?" |
| **The problem** | 120 servers across Azure, an office and an inherited AWS account; ransomware goes for the backups |
| **What must stay true** | no open management port, and no single person who can destroy the backups |
| **Track and tags** | Track 1 · SC-500 / SC-100 |

## 1. What was built, step by step
1. A server with **no public IP** and an NSG with default rules.
2. **Azure Bastion** (Developer tier) for the way in.
3. **Trusted launch**, **encryption at host**, attestation and a **Machine Configuration** baseline audit.
4. A **Recovery Services vault** with immutability (unlocked) and soft delete.
5. A **Resource Guard** and multi-user authorization.

## 2. Architecture
See [diagram.md](diagram.md) for the Mermaid version. The interactive version is `solution-report.html`.

## 3. What the live run showed
| Test | Result |
|---|---|
| Verify, healthy lab | 0 FAIL, step 6 skipped |
| Windows baseline on a new server | NonCompliant |
| First backup | 46 minutes |
| Stolen backup admin, guard linked | both operations refused |
| Same, guard unlinked | both allowed; data soft-deleted for about 14 days; 3 FAIL |
| Restore | 0 FAIL |

Evidence is in `../evidence/live/`.

## 4. Designed, not run
Just-in-time access, Defender for Servers, Azure Arc, Windows LAPS, the Bastion sign-in, a restore of the server.

## 5. Decisions and threats
[ADR-001](adr-001-the-second-key-and-unlocked-immutability.md) · [threat notes](threat-notes.md)
