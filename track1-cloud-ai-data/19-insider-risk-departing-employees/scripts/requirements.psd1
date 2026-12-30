# Pinned tools for T1·19. Install once:
#   Install-Module ExchangeOnlineManagement -RequiredVersion <version below> -Scope CurrentUser
#   Install-Module Microsoft.Graph.Authentication -RequiredVersion <version below> -Scope CurrentUser
@{
    Modules = @(
        @{ Name = 'ExchangeOnlineManagement';       MinimumVersion = '3.9.0' }    # Exchange Online and Security & Compliance PowerShell
        @{ Name = 'Microsoft.Graph.Authentication'; MinimumVersion = '2.25.0' }
    )
    PowerShell = '5.1'   # works on Windows PowerShell 5.1 and PowerShell 7+
}
