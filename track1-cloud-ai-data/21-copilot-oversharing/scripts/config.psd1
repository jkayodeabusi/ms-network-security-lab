# T1·21 · Preparing Microsoft 365 for Copilot · every value the lab uses lives here.
# RUN IN A DEV OR TRIAL TENANT. Real values go in config.local.psd1 (git-ignored).
@{
    TenantName  = 'YOUR-TENANT'               # the part before .sharepoint.com
    TenantId    = 'YOUR-TENANT-ID'
    OperatorUpn = 'YOUR-ADMIN-UPN'            # the account you sign in with. Also owns the lab site.
    PilotUser   = 'YOUR-PILOT-USER-UPN'       # an ordinary person, NOT in payroll and NOT an admin

    SitePath     = 't1-21-people-team'
    SiteTitle    = 'T1-21 People team'
    PayrollGroup = 'T1-21 Payroll'            # who should be able to read the salary file
    PilotGroup   = 'T1-21 Copilot pilot'      # who gets Copilot, once the site is fixed
    FileName     = 'salary-review-2027.csv'
    Marker       = 'AVS-SALARY-2027'          # the made-up word replay.ps1 searches for

    # THE BREAK-IT LINE (break-it.md): change $true to $false.
    FixedFirst = $true                        # $true = fix the site before Copilot. $false = leave it open to everyone.

    # ── Licence switches. Off by default.
    HasSam        = $false                    # $true only with a Copilot licence assigned, SAM Plan 1, or Microsoft 365 E7
    EnableLicence = $false                    # $true lets assign-licences.ps1 hand out Copilot licences you already own
    CopilotSku    = 'Microsoft_365_Copilot'   # check yours: assign-licences.ps1 lists what the tenant has
    GateMinutes   = 60                        # how fresh a passing verify.ps1 must be before licences go out
}
