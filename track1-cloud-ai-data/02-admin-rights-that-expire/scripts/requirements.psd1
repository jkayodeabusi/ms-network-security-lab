# Pinned tools for T1·02. Install once:
#   Install-Module Microsoft.Graph.Authentication -RequiredVersion <version below> -Scope CurrentUser
#   Azure CLI (winget install Microsoft.AzureCLI), then: az bicep install
# CHECK the versions on the day you record, and update this file if you move them.
# Tested 2026-12-16 with Microsoft.Graph.Authentication 2.42.0, Azure CLI 2.94.1, Bicep CLI 0.49.2.
@{
    Modules = @(
        @{ Name = 'Microsoft.Graph.Authentication'; MinimumVersion = '2.25.0' }
    )
    Tools   = @(
        @{ Name = 'Azure CLI'; MinimumVersion = '2.70.0' }    # az rest, az lock, az role, az monitor scheduled-query
        @{ Name = 'Bicep CLI'; MinimumVersion = '0.36.1' }    # required by the Graph Bicep extension v1.0.0; tested with 0.49.2
    )
    PowerShell = '5.1'   # works on Windows PowerShell 5.1 and PowerShell 7+
}
