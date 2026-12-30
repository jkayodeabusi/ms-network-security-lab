# Tools for T1·22. Install once, for your user only:
#   Install-Module <Name> -MinimumVersion <version below> -Scope CurrentUser
@{
    Modules = @(
        @{ Name = 'ExchangeOnlineManagement';       MinimumVersion = '3.7.0' }    # Get-MessageTraceV2 and the policy cmdlets
        @{ Name = 'Microsoft.Graph.Authentication'; MinimumVersion = '2.25.0' }
    )
    PowerShell = '5.1'   # works on Windows PowerShell 5.1 and PowerShell 7+
}
