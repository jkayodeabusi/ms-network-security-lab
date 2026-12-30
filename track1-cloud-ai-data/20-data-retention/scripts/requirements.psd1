# Pinned tools for T1·20. Install once:
#   Install-Module ExchangeOnlineManagement -RequiredVersion 3.11.1 -Scope CurrentUser
@{
    Modules    = @( @{ Name = 'ExchangeOnlineManagement'; MinimumVersion = '3.9.0' }, @{ Name = 'Microsoft.Graph.Authentication'; MinimumVersion = '2.0.0' } )   # 3.9.0 is Microsoft's floor for retention cmdlets
    PowerShell = '5.1'
}
