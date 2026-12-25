# T1·04 · Securing AI Agent Identities with Microsoft Entra Agent ID · every value the lab uses lives here.
# RUN IN A DEV OR TRIAL TENANT. The scripts only touch objects whose name starts with the prefix.
@{
    Prefix         = 'T1-04'
    TenantId       = 'YOUR-TENANT-ID'                     # dev tenant only
    UpnSuffix      = 'YOUR-TENANT.onmicrosoft.com'
    OperatorUpn    = 'YOUR-ADMIN-UPN'                     # the account you sign in with
    SubscriptionId = 'YOUR-SUBSCRIPTION-ID'               # a test subscription
    ResourceGroup  = 'rg-t104-cresswick'
    Location       = 'swedencentral'
    UsageLocation  = 'GB'

    # ── Before · the person who built the old agent, and has since left the bank
    Builder = @{ Alias = 't104.builder'; DisplayName = 'T1-04 Agent Builder' }

    # ── Step 1 · Entra can't tell you which plain app registrations are really agents. These words find the likely ones.
    AgentNameHints = @('agent', 'copilot', 'bot', 'assistant')

    # ── Step 3 · Who answers for the agent
    #   Group    a Microsoft 365 group with at least two people (this lab)
    #   Person   one person
    # THE BREAK-IT LINE (break-it.md): change 'Group' to 'Person'.
    SponsorType = 'Group'
    SponsorUsers = @(
        @{ Alias = 't104.lending.lead'; DisplayName = 'T1-04 Lending Lead' }
        @{ Alias = 't104.lending.ops';  DisplayName = 'T1-04 Lending Operations' }
    )
    SoloSponsor = @{ Alias = 't104.project.lead'; DisplayName = 'T1-04 Project Lead' }   # only used by the break-it

    # ── Step 5 · The agent's own account (no password, tied to this one agent), and what it may do on the loan applications
    #   site: read or write. SharePoint refuses the agent identity itself (HTTP 401), so it needs an account.
    AgentAccount = @{ Alias = 't104.loan.agent'; DisplayName = 'T1-04 Loan intake agent (account)' }
    SiteRole = 'read'

    # ── Step 8 · Conditional Access for agents. Microsoft lists Agent 365 plus Entra ID P1, or Microsoft 365 E7, so it's OFF.
    EnableAgentCa = $false
}
