# T1·03 · Securing Azure Workload Identities with Managed Identities and Federated Credentials · every value the lab uses lives here.
# RUN IN A DEV OR TRIAL TENANT. The user consent setting and the admin consent workflow apply to the WHOLE tenant.
@{
    Prefix         = 'T1-03'
    TenantId       = 'YOUR-TENANT-ID'                     # dev tenant only
    UpnSuffix      = 'YOUR-TENANT.onmicrosoft.com'
    SubscriptionId = 'YOUR-SUBSCRIPTION-ID'               # a test subscription
    ResourceGroup  = 'rg-t103-wrenfield'
    Location       = 'swedencentral'
    UsageLocation  = 'GB'

    # Test users who "clicked Accept". Passwords are random and thrown away; nobody signs in as them unless you reset one.
    TestUsers = @(
        @{ Alias = 't103.payroll1'; DisplayName = 'T1-03 Payroll 1' }
        @{ Alias = 't103.payroll2'; DisplayName = 'T1-03 Payroll 2' }
        @{ Alias = 't103.payroll3'; DisplayName = 'T1-03 Payroll 3' }
    )

    # ── Step 1 · Grant review. Apps you have checked and approved, by app (client) ID. They're listed, but not flagged.
    ApprovedAppIds = @()

    # ── Step 3 · User consent
    #   microsoft-user-default-low          verified publishers and your own apps, low-impact permissions only (this lab)
    #   microsoft-user-default-recommended  "Let Microsoft manage your consent settings", the default in a new tenant
    #   ''                                  no user consent at all
    UserConsentPolicy = 'microsoft-user-default-low'
    # THE BREAK-IT LINE (break-it.md): add 'Mail.Read' here, and users can say yes to mail access again.
    LowImpactScopes   = @('openid', 'profile', 'email', 'offline_access', 'User.Read')   # basic sign-in, nothing else

    # ── Step 4 · Admin consent workflow
    ReviewerUpns       = @()                              # who reviews requests; empty = OperatorUpn
    RequestExpiresDays = 7

    # ── Step 7 · No new secrets. Linked to the lab app only. For a whole tenant, start in report mode (guide Step 7).
    SecretPolicyName = 'T1-03 No client secrets'

    # ── Step 8 · Conditional Access for workload identities. Needs Workload ID Premium (separate licence), so it's OFF.
    EnableWorkloadIdCa = $false
    AllowedIpRanges    = @('203.0.113.0/24')              # example range: use the public IPs your app really calls from
}
