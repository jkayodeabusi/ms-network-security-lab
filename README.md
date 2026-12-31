# Microsoft Security Labs: Cloud, AI and Data · DevOps and DevSecOps

These are the labs for the SecureTechWithJKA Microsoft series. Each episode solves one real business problem by wiring
Microsoft services together, and each lab builds that solution two ways:

- **Code:** Bicep for Azure (plus the Graph Bicep extension where it covers the Entra object), and Microsoft Graph
  PowerShell for the rest of Entra.
- **Portal:** a click-through guide in `guide/` that reaches the same end state.

Every lab has a `verify.ps1` that reads the tenant back and prints PASS / FAIL / WARN / MANUAL per step, a
`break-it.md` that replays one bad decision, and a `teardown.ps1`.

> ⚠️ **Run these in a dev or trial tenant and a test subscription, never production.** Some settings, such as PIM
> rules for Global Administrator and Conditional Access, apply to the whole tenant. Each lab's README has a
> COST / LICENCE banner. Conditional Access policies deploy in report-only unless you pass `-Enforce`.
>
> **Licence check:** *Office 365 E5* is not *Microsoft 365 E5*. Office 365 E5 has no Entra ID P1/P2 and no Intune, so
> Conditional Access, PIM and device compliance fail. Each `deploy.ps1` checks the tenant's licences first and stops
> with the missing plan names (AAD_PREMIUM, AAD_PREMIUM_P2, INTUNE_A).

> **Status:** 24 of 48 labs built. T1·01 deployed to a dev tenant 2026-12-16 (report-only): `verify.ps1` all automated
> checks PASS, then torn down and read back (nothing left in the tenant or subscription). T1·02 ran live in the dev tenant on 2026-12-25: 32 PASS and 0 FAIL, broken, restored, then torn down (no test-user activation, no optimization agent). T1·03 ran live on 2026-12-25: 17 PASS and 0 FAIL, broken, restored, then torn down on 2026-12-27 (no consent screen as a user, no Conditional Access for workload identities, no app governance alert). T1·04 ran live on 2026-12-25: 18 PASS and 0 FAIL, broken, restored, then torn down (no Conditional Access for agents, no blast radius: extra licences). T2·02, T2·03, T2·05, T2·06, T2·07, T2·08, T2·09, T2·11, T2·12, T2·13 and T2·14 ran in a test GitHub org: all checks PASS (T2·02, T2·03 and T2·09 also in a test Azure DevOps project; T2·11 without its paid step; T2·07, T2·08 and T2·09 also in the Azure test subscription, torn down after). T2·01 ran its organization steps and its event hub live; its enterprise steps need a GitHub Enterprise Cloud trial. T2·17, T2·18 and T2·19 ran live with a stand-in for the AI: the walls and the numbers are real, the AI is a script. T2·15 ran live on 2026-12-24 and 2026-12-27: 12 PASS and 0 FAIL, then torn down (Defender trial off). T2·04, T2·10, T2·16 and T2·20 are designs with nothing to deploy. Each episode's open questions are listed as CHECK items and settled on the first
> live run.

## Track 1 · Microsoft · Cloud, AI and Data Security

28 episodes in five blocks; each block ends in an architecture checkpoint (ARCH), and the track ends in a capstone.
Episodes marked *Coming soon* get their lab folder when the episode is built.

| Code | Episode | Block | Needs | Report | Status |
|---|---|---|---|---|---|
| T1·01 | [Phishing-Resistant Sign-In with Microsoft Entra Passkeys and Conditional Access](track1-cloud-ai-data/01-phishing-resistant-sign-in/) | A · Identity and access | Entra ID P1/P2, Intune | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/01-phishing-resistant-sign-in/architecture/solution-report.html) | Deployed to a dev tenant 2026-12-16 (CA report-only; all automated checks PASS); torn down and read back the same day |
| T1·02 | [Just-in-Time Admin Access with Microsoft Entra Privileged Identity Management](track1-cloud-ai-data/02-admin-rights-that-expire/) | A · Identity and access | Entra ID P2 or ID Governance, Defender CSPM | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/02-admin-rights-that-expire/architecture/solution-report.html) | Run live 2026-12-25; torn down |
| T1·03 | [Securing Azure Workload Identities with Managed Identities and Federated Credentials](track1-cloud-ai-data/03-apps-without-secrets/) | A · Identity and access | Entra dev tenant (Global Administrator), Azure test subscription (Owner); Defender for Cloud Apps for Step 9 | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/03-apps-without-secrets/architecture/solution-report.html) | Run live 2026-12-25 and 2026-12-27, all checks PASS; torn down |
| T1·04 | [Securing AI Agent Identities with Microsoft Entra Agent ID](track1-cloud-ai-data/04-agent-identities/) | A · Identity and access | None for steps 1–7; Agent 365 or Microsoft 365 E7 for the optional step | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/04-agent-identities/architecture/solution-report.html) | Run live 2026-12-25; torn down |
| T1·05 | ARCH 1 · Designing a Zero Trust Identity Architecture with Microsoft Entra | A · Identity and access | — | — | Coming soon |
| T1·06 | [Building a Secure Azure Hub-and-Spoke Network with Virtual Network Manager and Azure Firewall](track1-cloud-ai-data/06-hub-spoke-network/) | B · Network | Azure, billed by the hour | — | Code and guide only; live run failed at the firewall |
| T1·07 | Connecting Factories to Azure with VPN, ExpressRoute and Entra Private Access | B · Network | — | — | Coming soon |
| T1·08 | [Protecting Public Web Apps on Azure with Front Door WAF and DDoS Protection](track1-cloud-ai-data/08-protecting-web-apps/) | B · Network | None; paid resources by the hour | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/08-protecting-web-apps/architecture/solution-report.html) | Run live 2026-12-30; torn down |
| T1·09 | [Removing Public Access to Azure PaaS with Private Endpoints and Network Security Perimeter](track1-cloud-ai-data/09-private-paas/) | B · Network | Azure test subscription; VMs, NAT gateways and AI Search are paid by the hour | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/09-private-paas/architecture/solution-report.html) | Run live 2026-12-30: 24 PASS, 0 FAIL, 1 MANUAL; torn down |
| T1·10 | ARCH 2 · Designing Azure Hybrid and Multicloud Network Security with SSE | B · Network | — | — | Coming soon |
| T1·11 | [Governing Azure Subscriptions at Scale with Management Groups and Azure Policy](track1-cloud-ai-data/11-governance-at-scale/) | C · Platform, workloads and AI apps | Azure test subscription (Owner); free apart from the small test resources | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/11-governance-at-scale/architecture/solution-report.html) | Run live 2026-12-30; torn down; no portal screenshots |
| T1·12 | Securing Azure Storage, SQL and Key Vault with Entra Auth and Microsoft Defender | C · Platform, workloads and AI apps | — | — | Coming soon |
| T1·13 | Securing Azure VMs with Bastion, Defender for Servers and Immutable Backups | C · Platform, workloads and AI apps | — | — | Coming soon |
| T1·14 | [Securing AKS, Container Apps and Azure Functions with Defender for Containers](track1-cloud-ai-data/14-containers-and-serverless/) | C · Platform, workloads and AI apps | Azure test subscription; AKS nodes and Defender for Containers are paid | — | Run live 2026-12-30; torn down; image findings and gated deployment not shown; architecture pack to come |
| T1·15 | [Securing an Azure AI App with AI Gateway, Prompt Shields and Defender for AI](track1-cloud-ai-data/15-securing-the-ai-app/) | C · Platform, workloads and AI apps | Azure test subscription (Owner), API Management Developer (billed by the hour), model quota; Defender for AI Services optional (paid, subscription wide) | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/15-securing-the-ai-app/architecture/solution-report.html) | Run live 2026-12-30: 12 PASS, 0 FAIL, broken, restored, then torn down (no Defender alert) |
| T1·16 | ARCH 3 · Designing Azure Workload Security Baselines with MCSB and Threat Modelling | C · Platform, workloads and AI apps | — | — | Coming soon |
| T1·17 | [Classifying Sensitive Data with Microsoft Purview Sensitivity Labels](track1-cloud-ai-data/17-sensitivity-labels/) | D · Data security and Microsoft 365 | Microsoft 365 E5 (trial is fine), dev or trial tenant | — | **Partly run live 2026-12-30**: 14 PASS, 0 FAIL; exact data match and simulation results not done |
| T1·18 | [Preventing Data Leaks with Microsoft Purview DLP Across Microsoft 365 and Endpoints](track1-cloud-ai-data/18-purview-dlp/) | D · Data security and Microsoft 365 | Microsoft 365 E5 or the Purview Suite (trial is fine), dev or trial tenant, a test laptop | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/18-purview-dlp/architecture/solution-report.html) | **Partly run live 2026-12-30**, in simulation: 10 PASS, 2 FAIL (partner mail refused); no laptop test, nothing enforced |
| T1·19 | [Detecting Data Theft by Departing Employees with Purview Insider Risk Management](track1-cloud-ai-data/19-insider-risk-departing-employees/) | D · Data security and Microsoft 365 | Microsoft 365 E5 or the Purview Suite (trial is fine), dev or trial tenant | — | **Live run in progress 2026-12-30**: built, break-it caught (15 PASS, 1 FAIL on purpose); no alert, restore or eDiscovery case yet |
| T1·20 | [Managing Data Retention and Deletion with Microsoft Purview Data Lifecycle Management](track1-cloud-ai-data/20-data-retention/) | D · Data security and Microsoft 365 | Microsoft 365 E5 or the Purview Suite (trial is fine), dev or trial tenant | — | **Partly run live 2026-12-30**: 11 PASS, 0 FAIL, 4 WARN; break-it run and restored; simulation results and file recovery not done |
| T1·21 | [Preparing Microsoft 365 for Copilot by Fixing Oversharing with Purview DSPM for AI](track1-cloud-ai-data/21-copilot-oversharing/) | D · Data security and Microsoft 365 | SharePoint Online; Copilot or SharePoint Advanced Management licence for Step 4; dev or trial tenant | — | **Partly run live 2026-12-30**: Steps 0 to 3, 3 FAIL fixed to 0; Copilot licence steps, DSPM and break-it not run live |
| T1·22 | [Protecting Email and SaaS Apps with Defender for Office 365 and Defender for Cloud Apps](track1-cloud-ai-data/22-email-and-saas-apps/) | D · Data security and Microsoft 365 | Microsoft 365 E5 (trial is fine), dev or trial tenant | — | **Partly run live 2026-12-30**: 12 PASS, 2 FAIL (tenant-wide settings not changed yet); mail tests, break-it and practice phish not done |
| T1·23 | ARCH 4 · Designing a Data Protection Architecture with Microsoft Purview | D · Data security and Microsoft 365 | — | — | Coming soon |
| T1·24 | [Managing Multicloud Exposure Across Azure, AWS and GCP with Defender for Cloud](track1-cloud-ai-data/24-multicloud-exposure/) | E · Detect and respond | Azure test subscription with a Defender CSPM trial, two AWS accounts; EC2 is billed by the hour | — | Partly run live 2026-12-30: deployed, both AWS accounts connected, 0 FAIL; no attack path yet, break-it and fix not run; GCP not connected |
| T1·25 | Building a Cost-Effective SIEM with Microsoft Sentinel | E · Detect and respond | — | — | Coming soon |
| T1·26 | [Automating Incident Response with Defender XDR, Sentinel Playbooks and Security Copilot](track1-cloud-ai-data/26-automated-response/) | E · Detect and respond | An Azure subscription and a mailbox | — | **Run live 2026-12-30**: attack, break-it and restore; attack disruption, Security Copilot and Perception explained only |
| T1·26 | Automating Incident Response with Defender XDR, Sentinel Playbooks and Security Copilot | E · Detect and respond | — | — | Coming soon |
| T1·27 | [ARCH 5 · Designing a Modern SOC with Microsoft Sentinel and Defender XDR](track1-cloud-ai-data/27-modern-soc-design/) | E · Detect and respond | — | — | **Design only**: nothing deployed |
| T1·28 | [CAPSTONE · Designing a Ransomware-Resilient Zero Trust Reference Architecture on Microsoft](track1-cloud-ai-data/28-capstone-ransomware-resilient-architecture/) | E · Detect and respond | — | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track1-cloud-ai-data/28-capstone-ransomware-resilient-architecture/architecture/solution-report.html) | **Design only**: nothing deployed |

Every lab has an `architecture/` folder: a Mermaid diagram with trust boundaries, a solution report, an ADR, threat
notes and the interactive report (official Azure icons; pick a path or a phase, or play the story). Real output
behind the exhibits sits in each lab's `evidence/`.

Every click-through guide has a real, redacted screenshot for each step, captured on the lab's first run so pages
show the lab's own objects. A guide whose lab hasn't run yet says so at the top and lists the shots to come
(T2·01 lists the enterprise pages still missing).

GitHub shows `.html` files as source code. The interactive reports are served by GitHub Pages from this repo (the
root `.nojekyll` file makes Pages serve every file as it is). Use the **Report** links above, or open any
`solution-report.html` from a local clone in your browser.

## Track 2 · Microsoft · DevOps and DevSecOps Security

Track 2 labs are code-led: the repo's own YAML (workflows, actions, templates) plus PowerShell scripts that call the
GitHub REST API through the GitHub CLI. They run **only in a test GitHub organization** (the scripts refuse an org
whose name doesn't contain `test`), and every repo they create is tagged so teardown removes only its own.

20 episodes in four blocks, same pattern as Track 1. Episodes marked *Coming soon* get their lab folder when the
episode is built.

| Code | Episode | Block | Needs | Report | Status |
|---|---|---|---|---|---|
| T2·01 | [Setting Up a Secure GitHub Enterprise with Entra ID SSO and SCIM](track2-devops-devsecops/01-github-enterprise-entra-sso-scim/) | A · Own the platform | GitHub Enterprise Cloud trial with managed users + Entra ID (P1 for group assignment); the baseline and leaver audit run in any org | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/01-github-enterprise-entra-sso-scim/architecture/solution-report.html) | Organization steps and event hub run live 2026-12-24: all checks PASS; **enterprise steps need a trial** |
| T2·02 | [Protecting GitHub Branches with Rulesets, CODEOWNERS and Merge Queue](track2-devops-devsecops/02-rulesets-codeowners-merge-queue/) | A · Own the platform | GitHub Free org (public repo), GitHub CLI; a second account for a full queue merge | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/02-rulesets-codeowners-merge-queue/architecture/solution-report.html) | Run live 2026-12-24, Azure Repos included: all checks PASS |
| T2·03 | [Replacing Personal Access Tokens with GitHub Apps and Workload Identity Federation](track2-devops-devsecops/03-github-apps-workload-identity-federation/) | A · Own the platform | GitHub Free org, GitHub CLI; Azure DevOps only for the optional step | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/03-github-apps-workload-identity-federation/architecture/solution-report.html) | Run live 2026-12-24: all checks PASS, Azure DevOps included; app federation is a public preview |
| T2·04 | [ARCH 1 · Designing a Secure DevOps Platform on GitHub Enterprise and Azure DevOps](track2-devops-devsecops/04-secure-devops-platform-design/) | A · Own the platform | Nothing: a design, no deploy | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/04-secure-devops-platform-design/architecture/solution-report.html) | Design complete |
| T2·05 | [Building Reusable GitHub Actions Workflows for 200 Repositories](track2-devops-devsecops/05-reusable-github-actions-workflows/) | B · Pipelines | GitHub Free org (public repos), GitHub CLI | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/05-reusable-github-actions-workflows/architecture/solution-report.html) | Run in a test org 2026-12-16: verify all PASS, break-it reproduced and restored; Azure Pipelines version run live 2026-12-27 |
| T2·06 | [Hardening GitHub Actions Runners and Workflows Against Supply Chain Attacks](track2-devops-devsecops/06-hardening-github-actions/) | B · Pipelines | GitHub org (Free plan runs every step, policies API included); Team/Enterprise Cloud + Azure only for optional private networking | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/06-hardening-github-actions/architecture/solution-report.html) | Run in a test org 2026-12-16: verify all PASS, tag rewrite replayed with the policy off and on, then restored; org settings torn down (repos kept); guide screenshots in |
| T2·07 | [Deploying to Azure from GitHub Actions Without Secrets Using OIDC](track2-devops-devsecops/07-azure-oidc-no-secrets/) | B · Pipelines | GitHub Free org (public repos), Azure test subscription (Owner) | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/07-azure-oidc-no-secrets/architecture/solution-report.html) | Run live 2026-12-24: verify all PASS, four attacks refused, wildcard break-in reproduced and restored, Azure torn down; guide screenshots in |
| T2·08 | [Zero-Downtime Azure App Deployments with Slots, Feature Flags and Release Gates](track2-devops-devsecops/08-zero-downtime-deployments/) | B · Pipelines | GitHub Free org (public repo), Azure test subscription (Owner); about $0.08 an hour while it runs | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/08-zero-downtime-deployments/architecture/solution-report.html) | Run live 2026-12-24: verify all PASS, 259 customer requests with 0 failed during the swap, broken build let in and then refused, Azure torn down; guide screenshots in |
| T2·09 | [Securing Packages and Build Provenance with Azure Artifacts and GitHub Attestations](track2-devops-devsecops/09-packages-build-provenance/) | B · Pipelines | GitHub Free org (public repos), Azure DevOps org connected to Entra ID, Azure test subscription (free identity) | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/09-packages-build-provenance/architecture/solution-report.html) | Run live 2026-12-24: all checks PASS; build identity removed after |
| T2·10 | [ARCH 2 · Designing Pipeline Trust Boundaries for GitHub Actions and Azure Pipelines](track2-devops-devsecops/10-pipeline-trust-boundaries/) | B · Pipelines | Nothing: a design, no deploy | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/10-pipeline-trust-boundaries/architecture/solution-report.html) | Design complete |
| T2·11 | [Stopping Leaked Secrets with GitHub Secret Scanning and Push Protection](track2-devops-devsecops/11-secret-scanning-push-protection/) | C · Guardrails in code | GitHub Free org (public repo); step 7 needs paid Secret Protection and is off | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/11-secret-scanning-push-protection/architecture/solution-report.html) | Run live 2026-12-24, all checks PASS; the paid step is not run |
| T2·12 | [Finding Code Vulnerabilities with GitHub CodeQL and Copilot Autofix](track2-devops-devsecops/12-codeql-copilot-autofix/) | C · Guardrails in code | GitHub Free org (public repo); no Copilot licence | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/12-codeql-copilot-autofix/architecture/solution-report.html) | Run live 2026-12-24, all checks PASS; weekly scan switched off |
| T2·13 | [Securing Open Source Dependencies with Dependabot and Dependency Review](track2-devops-devsecops/13-dependabot-dependency-review/) | C · Guardrails in code | GitHub Free org (public repo) | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/13-dependabot-dependency-review/architecture/solution-report.html) | Run live 2026-12-24, all checks PASS; repo archived |
| T2·14 | [Rolling Out GitHub Advanced Security Across 1,400 Repositories](track2-devops-devsecops/14-rolling-out-github-advanced-security/) | C · Guardrails in code | GitHub Free org (public repos) | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/14-rolling-out-github-advanced-security/architecture/solution-report.html) | Run live 2026-12-24 with six repos, all checks PASS; scans stopped |
| T2·15 | [Prioritising Code-to-Cloud Risk with Microsoft Defender for Cloud DevOps Security](track2-devops-devsecops/15-code-to-cloud-defender/) | C · Guardrails in code | GitHub Free org (public repos), Azure test subscription (Owner); Defender CSPM 30-day trial (paid after that) | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/15-code-to-cloud-defender/architecture/solution-report.html) | Run live 2026-12-24 and 2026-12-27, all checks PASS; torn down |
| T2·16 | [ARCH 3 · Designing a DevSecOps Scanning Strategy: Prevention-First or Gate-Based](track2-devops-devsecops/16-devsecops-scanning-strategy/) | C · Guardrails in code | Nothing: a design, no deploy | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/16-devsecops-scanning-strategy/architecture/solution-report.html) | Design complete |
| T2·17 | [Securing the GitHub Copilot Coding Agent Against Prompt Injection](track2-devops-devsecops/17-copilot-agent-prompt-injection/) | D · Agentic DevOps | GitHub Free org (public repos), GitHub CLI; a paid Copilot seat only for the real agent | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/17-copilot-agent-prompt-injection/architecture/solution-report.html) | Run live 2026-12-25 with a stand-in for the agent: all checks PASS; **the real Copilot agent is not run** |
| T2·18 | [Building Safe AI Automation with GitHub Agentic Workflows and MCP](track2-devops-devsecops/18-agentic-workflows-mcp/) | D · Agentic DevOps | GitHub Free org (public repo), Azure DevOps project; an AI engine only for the real workflow | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/18-agentic-workflows-mcp/architecture/solution-report.html) | Run live 2026-12-25 with a stand-in for the AI: all checks PASS; the real workflow compiles (2026-12-27), **but no AI has run it** |
| T2·19 | [AI-Assisted Incident Response on Azure with Application Insights and SRE Agent](track2-devops-devsecops/19-incident-response-sre-agent/) | D · Agentic DevOps | GitHub Free org (public repo), Azure test subscription (Owner); about $0.08 an hour while it runs; the real SRE Agent is paid and off | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/19-incident-response-sre-agent/architecture/solution-report.html) | Run live 2026-12-25 with a stand-in for the AI: all checks PASS, Azure torn down; **Azure SRE Agent is not run** |
| T2·20 | [CAPSTONE · Designing a Code-to-Cloud Reference Architecture for Agentic DevOps on Microsoft](track2-devops-devsecops/20-capstone-code-to-cloud/) | D · Agentic DevOps | Nothing: a design, with a model you can run in Node.js | [interactive](https://jkayodeabusi.github.io/ms-network-security-lab/track2-devops-devsecops/20-capstone-code-to-cloud/architecture/solution-report.html) | Design complete |


## Learning resources

Study material beside the labs: an SC-500 admin consent lab for your own tenant, and a walkthrough of the Defender ecosystem (deck and video script). See [learning-resources](learning-resources/).

## Your tenant values stay on your machine

Each lab reads `scripts/config.psd1` (placeholders, committed) and then `scripts/config.local.psd1` (your values,
**git-ignored**). Create the local file next to `config.psd1`:

```powershell
@{
    TenantId       = '<your dev tenant ID>'
    UpnSuffix      = '<yourtenant>.onmicrosoft.com'
    OperatorUpn    = '<the admin account you sign in with>'
    SubscriptionId = '<your test subscription ID>'
    BreakGlassUpns = @('<bg-01@...>', '<bg-02@...>')   # EXISTING emergency-access accounts
}
```

The scripts stop if you're signed in to a different tenant or as a different account, and they refuse to run until
at least one break-glass account is listed. Run-time snapshots go to `state/`, which is also git-ignored.

## Tools

Microsoft Graph PowerShell (`Microsoft.Graph.Authentication`), Azure CLI and Bicep CLI. Versions are pinned in each
lab's `scripts/requirements.psd1`.

## Licence

[MIT](LICENSE).
