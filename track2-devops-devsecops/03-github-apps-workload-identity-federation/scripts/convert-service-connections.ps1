<#
.SYNOPSIS
    T2·03 Step 8 · Azure DevOps: lists Azure service connections by how they sign in, and converts one to federation.
.DESCRIPTION
    Without -Convert it only lists: Secret (needs rotating), Federated, the old issuer that retires on 1 July 2027, and
    whether several projects share it. -Convert changes ONE named connection. You can go back for 7 days (facts D3).
    It converts only connections Azure DevOps created itself; do the others by hand.
    Needs: Azure CLI, signed in to the tenant of the Azure DevOps org; Administrator on the service connection.
.EXAMPLE
    ./convert-service-connections.ps1 -Organization https://dev.azure.com/<org> -Project <project>
    ./convert-service-connections.ps1 -Organization https://dev.azure.com/<org> -Project <project> -Convert larkfield-prod-reader -WhatIf
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [string] $Organization, [Parameter(Mandatory)] [string] $Project, [string] $Convert)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
$ado = '499b84ac-1321-427f-aa17-267ca6975798'   # Azure DevOps itself, the same ID in every tenant
$base = "$($Organization.TrimEnd('/'))/$([uri]::EscapeDataString($Project))/_apis/serviceendpoint/endpoints"
$raw = Invoke-Native { & az rest --resource $ado -m GET -u "${base}?type=azurerm&includeDetails=true&api-version=7.1" -o json } | Out-String
if ($LASTEXITCODE -ne 0) { throw "Could not list service connections: $raw" }
$all = @(($raw | ConvertFrom-Json).value)

$all | ForEach-Object {
    $auth = $_.authorization | ConvertTo-Json -Depth 5 -Compress      # look for the issuer's host, not a property name
    [pscustomobject]@{
        Name   = $_.name
        SignIn = switch ($_.authorization.scheme) { 'ServicePrincipal' { 'SECRET' } 'WorkloadIdentityFederation' { 'Federated' } default { $_ } }
        Issuer = if ($auth -like '*vstoken.dev.azure.com*') { 'OLD: retires 2027-07-01' } elseif ($auth -like '*login.microsoftonline.com*') { 'Entra' } else { '-' }
        MadeBy = $_.data.creationMode
        Shared = @($_.serviceEndpointProjectReferences).Count -gt 1
    }
} | Sort-Object SignIn -Descending | Format-Table -AutoSize | Out-String | Write-Host
if (-not $Convert) { return }

$c = @($all | Where-Object name -eq $Convert)
if ($c.Count -ne 1) { throw "Expected one connection named '$Convert', found $($c.Count)." }
$c = $c[0]
if ($c.authorization.scheme -ne 'ServicePrincipal') { throw "'$Convert' doesn't sign in with a service principal secret; nothing to convert." }
if ($c.data.creationMode -ne 'Automatic') { throw "'$Convert' was created by hand: add the federated credential yourself (guide G8)." }
if (@($c.serviceEndpointProjectReferences).Count -gt 1) { throw "'$Convert' is shared by several projects: stop sharing it first (guide G8)." }
if (-not $PSCmdlet.ShouldProcess($Convert, 'convert from secret to workload identity federation')) { return }
$c.authorization.scheme = 'WorkloadIdentityFederation'
$c.data.PSObject.Properties.Remove('revertSchemeDeadline')
$tmp = [IO.Path]::GetTempFileName()
try {
    [IO.File]::WriteAllText($tmp, ($c | ConvertTo-Json -Depth 10))      # a file avoids PS 5.1 breaking the quotes
    $o = Invoke-Native { & az rest --resource $ado -m PUT -u "$base/$($c.id)?operation=ConvertAuthenticationScheme&api-version=7.1" --headers 'content-type=application/json' -b "@$tmp" -o json } | Out-String
    if ($LASTEXITCODE -ne 0) { throw "Conversion failed: $o" }
} finally { Remove-Item $tmp -Force }
Write-Ok "$Convert now signs in with federation. Run azure-pipelines/smoke-test.yml, then delete the old secret after 7 days."
