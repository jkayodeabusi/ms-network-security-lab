# Pinned tools for T1·21. Install once:
#   Install-Module Microsoft.Online.SharePoint.PowerShell -MinimumVersion 16.0.27215.12000 -Scope CurrentUser
#   Install-Module Microsoft.Graph.Authentication -MinimumVersion 2.25.0 -Scope CurrentUser
@{
    Modules    = @(
        @{ Name = 'Microsoft.Online.SharePoint.PowerShell'; MinimumVersion = '16.0.27215.12000' }   # site scripts
        @{ Name = 'Microsoft.Graph.Authentication'; MinimumVersion = '2.25.0' }                     # file, search, licence and usage scripts
    )
    PowerShell = '5.1'   # the SharePoint module is a Windows PowerShell module
}
