# Tools for T1·17. Install once:
#   Install-Module ExchangeOnlineManagement -MinimumVersion 3.2.0 -Scope CurrentUser
#   Install-Module Microsoft.Graph.Authentication -MinimumVersion 2.25.0 -Scope CurrentUser
#   EDM Upload Agent: the link is on
#   https://learn.microsoft.com/en-us/purview/sit-get-started-exact-data-match-hash-upload
@{
    Modules = @(
        @{ Name = 'ExchangeOnlineManagement';       MinimumVersion = '3.2.0' }     # Connect-IPPSSession
        @{ Name = 'Microsoft.Graph.Authentication'; MinimumVersion = '2.25.0' }
    )
    PowerShell = '5.1'
}
