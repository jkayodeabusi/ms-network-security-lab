# T1·19 · Detecting Data Theft by Departing Employees · every value the lab uses lives here.
# RUN IN A DEV OR TRIAL TENANT. The scripts only touch objects whose name starts with the prefix.
@{
    Prefix         = 'T1-19'
    TenantId       = 'YOUR-TENANT-ID'                     # dev tenant only
    UpnSuffix      = 'YOUR-TENANT.onmicrosoft.com'
    OperatorUpn    = 'YOUR-ADMIN-UPN'                     # the account you sign in with
    SharePointName = 'YOUR-TENANT'                        # the part before .sharepoint.com
    UsageLocation  = 'GB'
    LicenceSkus    = @('SPE_E5')                          # must include Insider Risk Management. Office 365 E5 does not. check-licence.ps1 lists yours

    # ── Before · two made-up people who have both resigned. HR knows about both.
    #   InHrFeed: does HR's nightly file to Purview include this person?
    # THE BREAK-IT LINE (break-it.md): change the colleague's $true to $false.
    Leavers = @(
        @{ Alias = 't119.chemist';   DisplayName = 'T1-19 Senior Chemist';   ResignedDaysAgo = 1; LastDayInDays = 28; InHrFeed = $true }
        @{ Alias = 't119.colleague'; DisplayName = 'T1-19 Lab Colleague';    ResignedDaysAgo = 1; LastDayInDays = 28; InHrFeed = $true }
    )
    SampleFiles = 40                                      # small text files, all made up

    # ── Step 2 · The job ID the Purview portal gives you when you create the HR connector. Put yours in config.local.psd1.
    HrConnectorJobId = 'YOUR-JOB-ID'

    # ── Step 6 · Audit records the one-year default does NOT cover (they'd go after 180 days)
    AuditRecordTypes = @('CopilotInteraction', 'DLPEndpoint')
    AuditDuration    = 'TwelveMonths'
    AuditPriority    = 119                                # 1 is highest. No two policies may share a number
}
