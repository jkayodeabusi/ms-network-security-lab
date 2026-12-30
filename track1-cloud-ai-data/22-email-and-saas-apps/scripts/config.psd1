# T1·22 · Protecting Email and SaaS Apps · every value the lab uses lives here.
# RUN IN A DEV OR TRIAL TENANT. Real tenant values go in config.local.psd1 (git-ignored).
@{
    Prefix        = 'T1-22'
    TenantId      = 'YOUR-TENANT-ID'
    UpnSuffix     = 'YOUR-TENANT.onmicrosoft.com'
    OperatorUpn   = 'YOUR-ADMIN-UPN'            # the account you sign in with
    UsageLocation = 'GB'
    LicenseSku    = 'SPE_E5'                    # Microsoft 365 E5. Four free seats needed. deploy.ps1 lists yours if this one is missing

    # Test people. All fictional. Nobody signs in as them unless you reset a password.
    # The CFO's display name has no prefix, because the fake mail has to copy it exactly.
    Cfo     = @{ Alias = 't122.cfo'; DisplayName = 'Morgan Ellery' }
    Finance = @(
        @{ Alias = 't122.payables'; DisplayName = 'T1-22 Accounts Payable' }
        @{ Alias = 't122.payroll';  DisplayName = 'T1-22 Payroll' }
    )
    Office  = @(
        @{ Alias = 't122.office'; DisplayName = 'T1-22 Front Office' }
    )

    # ── Step 2 · Watch for people pretending to be the CFO.
    # THE BREAK-IT LINE (break-it.md): change $true to $false.
    ProtectCfo = $true

    # ── Step 5 · The practice phish, from Microsoft's own payload list. This one asks the reader to sign in to see an invoice.
    PayloadName      = 'Outstanding Invoice'
    LoginPageLike    = 'Microsoft*'                 # the fake sign-in page, in English
    SimulationDays   = 3

    # ── Step 6 · Whole-tenant settings. Only changed with deploy.ps1 -Enforce. The old values are saved and put back by teardown.ps1.
    SharingCapability = 'externalUserSharingOnly'      # new and existing guests, who must sign in. No "Anyone" links
    AllowInvitesFrom  = 'adminsAndGuestInviters'
}
