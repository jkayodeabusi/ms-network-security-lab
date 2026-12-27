# Pinned tools for T1·03. Install once:
#   Install-Module Microsoft.Graph.Authentication -RequiredVersion <version below> -Scope CurrentUser
#   Azure CLI (winget install Microsoft.AzureCLI), then: az bicep install
@{
    Modules = @(
        @{ Name = 'Microsoft.Graph.Authentication'; MinimumVersion = '2.25.0' }
    )
    Tools   = @(
        @{ Name = 'Azure CLI'; MinimumVersion = '2.70.0' }    # az login --identity --client-id, az deployment, az container
        @{ Name = 'Bicep CLI'; MinimumVersion = '0.36.1' }    # required by the Graph Bicep extension v1.0.0
    )
    PowerShell = '5.1'   # works on Windows PowerShell 5.1 and PowerShell 7+
}
