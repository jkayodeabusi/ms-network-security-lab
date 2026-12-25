# T1·02 · Just-in-Time Admin Access with Microsoft Entra Privileged Identity Management · every value the lab uses lives here.
# RUN IN A DEV OR TRIAL TENANT. PIM role settings for Global Administrator apply to the WHOLE tenant.
@{
    Prefix         = 'T1-02'
    TenantId       = 'YOUR-TENANT-ID'                     # dev tenant only
    UpnSuffix      = 'YOUR-TENANT.onmicrosoft.com'
    SubscriptionId = 'YOUR-SUBSCRIPTION-ID'               # a test subscription
    ResourceGroup  = 'rg-t102-prod'                       # stands in for "production"; PIM for Owner is scoped HERE
    Location       = 'swedencentral'                      # some subscriptions have 0 free App Service quota in busy regions: change this if deploy says 'quota'
    UsageLocation  = 'GB'
    AlertEmail     = ''                                   # optional; empty = alerts show in the portal only

    # ── Step 1 · Break-glass. EXISTING accounts you created yourself (guide Step 1). The lab never creates,
    #    changes or deletes them. deploy.ps1 refuses to run unless at least one of them is an ACTIVE Global Admin.
    BreakGlassUpns = @()                                  # e.g. 'bg-01@YOUR-TENANT.onmicrosoft.com'
    MinBreakGlass  = 2                                    # Microsoft: at least two (facts.md P10)

    # Test users. Passwords are random and thrown away; nobody signs in as them unless you issue a TAP.
    TestUsers = @(
        @{ Alias = 't102.admin1';     DisplayName = 'T1-02 Admin 1';      Kind = 'admin' }
        @{ Alias = 't102.admin2';     DisplayName = 'T1-02 Admin 2';      Kind = 'admin' }
        @{ Alias = 't102.contractor'; DisplayName = 'T1-02 Contractor';   Kind = 'contractor' }
        @{ Alias = 't102.helpdesk';   DisplayName = 'T1-02 Help desk';    Kind = 'helpdesk' }
        @{ Alias = 't102.dublin1';    DisplayName = 'T1-02 Dublin user 1'; Kind = 'dublin' }
        @{ Alias = 't102.dublin2';    DisplayName = 'T1-02 Dublin user 2'; Kind = 'dublin' }
        @{ Alias = 't102.exec1';      DisplayName = 'T1-02 Executive 1';  Kind = 'exec' }
        @{ Alias = 't102.approver1';  DisplayName = 'T1-02 Approver 1';   Kind = 'approver' }
        @{ Alias = 't102.approver2';  DisplayName = 'T1-02 Approver 2';   Kind = 'approver' }
    )

    # Built-in role template IDs (CHECK against "Microsoft Entra built-in roles" before recording).
    Roles = @{
        GlobalAdministrator        = '62e90394-69f5-4237-9190-012177145e10'
        PrivilegedRoleAdministrator = 'e8611ab8-c189-46e8-94e1-60213ab1f814'
        HelpdeskAdministrator      = '729827e3-9c14-49f7-bb1b-9608f156bbb8'
        SecurityReader             = '5d6b6bb7-de71-4623-b4af-96380a352509'
        AzureOwner                 = '8e3af657-a8ff-443c-a75c-2fe8c4bcb635'   # Azure built-in Owner
    }

    # ── Step 2 · PIM for Entra roles (Global Administrator, Privileged Role Administrator)
    EntraPim = @{
        MaxActivationHours = 2
        RequireApproval    = $true
        AuthContextId      = 'c1'     # activation requires the CA policy bound to this authentication context
        EligibleExpiryDays = 180      # eligible assignments expire too
    }

    # ── Step 3 · PIM for the Azure Owner role on the "production" resource group
    # THE BREAK-IT LINE (break-it.md): RequireApproval $false and MaxActivationHours 8.
    OwnerPim = @{
        RequireApproval    = $true
        MaxActivationHours = 2
        ContractEndDate    = '2027-03-31'   # the contractor's eligibility ends with the contract
    }

    # ── Step 5 · Administrative units
    DublinAuName    = 'T1-02 Dublin'
    ExecRmauName    = 'T1-02 Executives (restricted)'

    # ── Step 8 · Protected actions
    ProtectedActionsAuthContextId = 'c2'
    PhishingResistantStrengthId   = '00000000-0000-0000-0000-000000000004'   # built-in "Phishing-resistant MFA"

    # ── Step 10 · Bulk conversion
    BulkCsv = 'bulk-assignments.csv'

    # Policy checks verify.ps1 applies no matter what this file says (so the break-it can't hide from it).
    GlobalAdminMax       = 4     # fewer than five (facts.md P11)
    SubscriptionOwnerMax = 3     # facts.md P12
}
