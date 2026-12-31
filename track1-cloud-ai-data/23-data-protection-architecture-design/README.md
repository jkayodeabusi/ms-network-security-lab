# Designing a Data Protection Architecture with Microsoft Purview

T1·23, an architecture checkpoint. **This is a design. There is no lab here: nothing was deployed, run or tested.** Facts were checked against Microsoft Learn on 30 December 2026.

Open [architecture/solution-report.html](architecture/solution-report.html) for the clickable diagram.

## The problem

A drug maker and a contract research organisation (CRO) start working as one. The drug maker's work lives in Microsoft 365. The CRO's lives in Azure SQL, Cosmos DB and Synapse. Both now want Copilot.

## Three designs

| | Design | Verdict |
|---|---|---|
| A | Stretch Purview sensitivity labels into every database | Rejected. Purview data governance, which Data Map belongs to, is retiring and takes no new accounts. Azure SQL no longer enforces label access policies. |
| B | Encrypt everything with customer keys and call it done | Rejected. Keys don't stop an authorised user or Copilot, and some encryption settings can only be chosen when a resource is created. |
| C | Purview for Microsoft 365, Azure's own controls for the data stores, one way of naming data | **Chosen.** |

## What enforces what

| Data | Who names it | What enforces | What watches |
|---|---|---|---|
| Files, mail, chat | Sensitivity labels | Label encryption, DLP | Insider Risk, DSPM |
| Copilot | The same labels | User permissions first, then the DLP rule for Copilot; Restricted Content Discovery for whole sites | DSPM, audit |
| Azure SQL | SQL Data Discovery & Classification, named like the labels | Entra sign-in, Always Encrypted for identifiers, TDE (customer key if the contract needs it) | Auditing, Defender for Databases, Defender CSPM discovery |
| Synapse | Classification on dedicated pools (not serverless) | Entra-only authentication | Auditing, Defender for SQL (dedicated pools) |
| Cosmos DB | By hand | Entra-based access, customer key if required | Defender for Cosmos DB (NoSQL API only) |
| Storage and Data Lake | Defender sensitive data discovery | Access controls, encryption | Defender for Storage |

## Decide before you build

- **Creation-time settings.** Synapse workspace double encryption and Storage infrastructure encryption can't be added later. For the CRO's existing resources that means a new resource and a migration.
- **One-way settings.** A Cosmos DB customer key can be added to an existing account, and can't be removed.
- **Two tenants.** The CRO won't see the drug maker's label names. Encryption still applies, and cross-tenant access must allow the Rights Management service.
- **Copilot retention.** From 15 January 2027 the old "Teams chats and Copilot interactions" policies cover Teams only.

## Licences and cost

Nothing to run, so nothing to pay. Building it would need Microsoft 365 E5 or the Purview Suite for the full Purview set, a Microsoft 365 Copilot licence, and billed Defender for Cloud plans.

## Not done

- Nothing here has been built or tested.
- The design reuses what T1·12 and T1·17 to T1·22 build. It hasn't yet been re-read against their live results, and several of those aren't finished.
- Preview features are marked as preview. They aren't exam answers.
