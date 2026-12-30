# T1·20 · Managing Data Retention and Deletion with Microsoft Purview · every value the lab uses lives here.
# RUN IN A DEV OR TRIAL TENANT. The scripts only touch objects whose name starts with the prefix.
@{
    Prefix       = 'T1-20'
    TenantId     = 'YOUR-TENANT-ID'                 # dev tenant only
    OperatorUpn  = 'YOUR-ADMIN-UPN'                 # the account you sign in with
    PilotMailbox = 'YOUR-PILOT-MAILBOX'             # one test user. Never a real person's mailbox
    PilotSite    = 'YOUR-PILOT-SITE-URL'            # one test SharePoint site
    ReviewerUpn  = 'YOUR-REVIEWER-UPN'              # approves deletions (disposition review)

    # ── make-pilot.ps1 · licences for the test adviser
    UsageLocation = 'GB'
    LicenceSkus   = @('SPE_E5')

    # ── Before · the policy nobody remembered: Teams chats deleted after a year
    OldPolicy = @{ Action = 'Delete'; Days = 365 }

    # ── Step 1 · Adaptive scope: whoever has this Department in Entra
    Department = 'Client Advice'

    # ── Step 2 · Retention policies. 2557 days = 7 x 365 + 2 leap days. 2555 would fall a day or two short of 7 calendar years.
    #   KeepAndDelete   keep it for Days, then delete it (this lab)
    #   Delete          only delete it after Days. Keeps nothing
    # THE BREAK-IT LINE (break-it.md): change 'KeepAndDelete' to 'Delete'.
    ClientChatAction = 'KeepAndDelete'
    ClientDays       = 2557

    # ── Step 3 · Retention labels
    MarketingDays = 365

    # ── Step 4 · Auto-apply conditions
    MarketingQuery = '"marketing draft"'
    ClientSit      = 'International Banking Account Number (IBAN)'

    # ── Step 5 · Copilot prompts and responses. The six app names must be sent together (preview parameter).
    EnableCopilotPolicy = $true

    # ── Step 7 · Microsoft 365 Backup is pay-as-you-go. Portal only in this lab. Set to $true once YOU have switched it on.
    BackupSwitchedOn = $false
}
