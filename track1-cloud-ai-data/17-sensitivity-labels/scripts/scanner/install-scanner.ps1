<#
.SYNOPSIS
    T1·17 · Step 8 · The scanner for old file shares. DISCOVERY ONLY unless you pass -Enforce.
.DESCRIPTION
    Run on the scanner computer, in Windows PowerShell as an administrator. You need:
      - Windows Server (a supported Windows client is fine for a test), SQL Server or SQL Express, the Purview Information Protection client
      - a Windows service account, and the same person in Entra ID with a licence
      - a scanner cluster and a content scan job from the Purview portal (guide Step 8)
      - an app registration with a certificate for sign-in (no client secret in this script)
.EXAMPLE
    .\install-scanner.ps1 -SqlInstance '.\SQLEXPRESS' -Cluster 'T1-17' -AppId <id> -TenantId <id> -Thumbprint <thumbprint> -DelegatedUser <upn>
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [string] $SqlInstance, [Parameter(Mandatory)] [string] $Cluster, [Parameter(Mandatory)] [string] $AppId,
    [Parameter(Mandatory)] [string] $TenantId, [Parameter(Mandatory)] [string] $Thumbprint, [Parameter(Mandatory)] [string] $DelegatedUser,
    [switch] $Enforce
)
$ErrorActionPreference = 'Stop'
Import-Module PurviewInformationProtection
$account = Get-Credential -Message 'The scanner service account, as DOMAIN\name'
if ($PSCmdlet.ShouldProcess($Cluster, 'install the scanner service')) {
    Install-Scanner -SqlServerInstance $SqlInstance -Cluster $Cluster -ServiceUserCredentials $account
    Set-Authentication -AppId $AppId -TenantId $TenantId -CertificateThumbprint $Thumbprint -CertificateStoreLocation LocalMachine -DelegatedUser $DelegatedUser -OnBehalfOf $account
}
if ($Enforce) {
    Write-Warning 'Enforcing changes real files. Read the discovery report first.'
    if ($PSCmdlet.ShouldProcess($Cluster, 'let the scanner label files')) { Set-ScannerContentScan -Schedule Manual -Enforce On }
}
if ($PSCmdlet.ShouldProcess($Cluster, 'start a scan')) { Restart-Service -Name 'Microsoft Purview Information Protection Scanner'; Start-Scan; Get-ScanStatus }
