# Pinned tools for T1·08. No PowerShell modules are needed.
#   Azure CLI (winget install Microsoft.AzureCLI), then: az bicep install
@{
    Modules = @()
    Tools   = @(
        @{ Name = 'Azure CLI'; MinimumVersion = '2.70.0' }
        @{ Name = 'Bicep CLI'; MinimumVersion = '0.36.1' }
        @{ Name = 'curl.exe';  MinimumVersion = '7.83.0' }   # ships with Windows 11; used for the test traffic
    )
    PowerShell = '5.1'
}
