# Pinned tools for T1·07.
@{
    Modules    = @( @{ Name = 'Microsoft.Graph.Authentication'; MinimumVersion = '2.25.0' } )   # only private-access.ps1
    Tools      = @(
        @{ Name = 'Azure CLI'; MinimumVersion = '2.70.0' }
        @{ Name = 'Bicep CLI'; MinimumVersion = '0.36.1' }
        @{ Name = 'ssh-keygen'; MinimumVersion = '8.0' }    # ships with Windows
    )
    PowerShell = '5.1'
}
