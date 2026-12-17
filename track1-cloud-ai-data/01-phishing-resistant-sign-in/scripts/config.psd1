# T1·01 · Phishing-Resistant Sign-In with Microsoft Entra Passkeys and Conditional Access · every value the scripts use lives here.
# Edit this file, not the scripts. Run in a DEV / TRIAL tenant only.
@{
    Prefix          = 'T1-01'

    # Your dev tenant
    TenantId        = 'YOUR-DEV-TENANT.onmicrosoft.com'
    UpnSuffix       = 'YOUR-DEV-TENANT.onmicrosoft.com'

    # The Graph Bicep deployment runs inside an (empty) resource group. No Azure resources are created.
    SubscriptionId  = 'YOUR-SUBSCRIPTION-ID'
    ResourceGroup   = 'rg-t101-graph-bicep'
    Location        = 'uksouth'

    # REQUIRED. Your EXISTING emergency-access accounts. The scripts never create them.
    # Every CA policy excludes these accounts, and nothing else.
    BreakGlassUpns  = @(
        # 'breakglass01@YOUR-DEV-TENANT.onmicrosoft.com'
    )

    # Step 1 · pilot claims agents (test users created by deploy.ps1; their passwords are random and never shown)
    PilotUsers      = @(
        @{ Alias = 't101.claims1'; DisplayName = 'Claims Agent 1 (T1-01 test)' }
        @{ Alias = 't101.claims2'; DisplayName = 'Claims Agent 2 (T1-01 test)' }
    )
    UsageLocation   = 'GB'

    # Step 3 · Temporary Access Pass
    Tap             = @{
        IsUsableOnce             = $true
        DefaultLifetimeInMinutes = 60
        MinimumLifetimeInMinutes = 60
        MaximumLifetimeInMinutes = 480
        DefaultLength            = 8
    }

    # Step 7 · Intune Windows compliance
    Compliance      = @{
        OsMinimumVersion     = '10.0.22631'   # Windows 11 23H2
        BitLockerEnabled     = $true
        SecureBootEnabled    = $true
        CodeIntegrityEnabled = $true
    }

    # Step 9 · admin roles that also need phishing-resistant MFA (built-in role template IDs)
    AdminRoleTemplateIds = @(
        '62e90394-69f5-4237-9190-012177145e10'  # Global Administrator
        'e8611ab8-c189-46e8-94e1-60213ab1f814'  # Privileged Role Administrator
        '194ae4cb-b126-40b2-bd5b-6091b380977d'  # Security Administrator
        'b1be1c3e-b65d-4f19-8427-f6fa0d97feb9'  # Conditional Access Administrator
        '0526716b-113d-4c15-b2c8-68e3c22b9f80'  # Authentication Policy Administrator
        '729827e3-9c14-49f7-bb1b-9608f156bbb8'  # Helpdesk Administrator
        'fe930be7-5e62-47db-91af-98c3a49a38b1'  # User Administrator
    )

    # Step 9 · built-in "Phishing resistant MFA" authentication strength
    PhishingResistantStrengthId = '00000000-0000-0000-0000-000000000004'

    # Steps 11-12 · risk levels
    SignInRiskLevels = @('high', 'medium')
    UserRiskLevels   = @('high')

    # Step 13 · block outside the office + strict location enforcement (CAE, beta session control)
    StrictCae          = $true
    # Your office's public egress IPs (CIDR). The placeholder is a documentation range: put your real ones in
    # config.local.psd1. Every IP your pilot users sign in from must be listed, or they're blocked once enforced.
    TrustedOfficeCidrs = @('203.0.113.0/24')

    # BREAK-IT lives here. Extra groups (by display name) excluded from the CA policies.
    # Correct value: empty. The break-it adds the claims pilot group as a "temporary exclusion".
    ExtraExcludeGroupNames = @()
}
