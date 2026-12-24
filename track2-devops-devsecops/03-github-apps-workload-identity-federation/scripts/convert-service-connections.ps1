<#
.SYNOPSIS
    T2·03 Step 8 · Azure DevOps: lists Azure service connections by how they sign in, and converts one to federation.
.DESCRIPTION
    Without -Convert it only lists: Secret (needs rotating), Federated, the old issuer that retires on 1 July 2027, and
    whether several projects share it. -Convert changes ONE named connection. You can go back for 7 days (facts D3).
    -Back returns that connection to its secret, inside the 7 days. The change takes up to a minute, so the script reads it
    back before it says OK: until then, pipelines still sign in the old way.
    It converts only connections Azure DevOps created itself; do the others by hand.
    Needs: Azure CLI, signed in to the tenant of the Azure DevOps org; Administrator on the service connection.
.EXAMPLE
    ./convert-service-connections.ps1 -Organization https://dev.azure.com/<org> -Project <project>
    ./convert-service-connections.ps1 -Organization https://dev.azure.com/<org> -Project <project> -Convert larkfield-prod-reader -WhatIf
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param([Parameter(Mandatory)] [string] $Organization, [Parameter(Mandatory)] [string] $Project, [string] $Convert, [switch] $Back)

. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
# az is a .cmd file on Windows: an & inside a URL would end the command. That's why the parameters go in --url-parameters.
$ado = '499b84ac-1321-427f-aa17-267ca6975798'   # Azure DevOps itself, the same ID in every tenant
$base = "$($Organization.TrimEnd('/'))/$([uri]::EscapeDataString($Project))/_apis/serviceendpoint/endpoints"
$raw = Invoke-Native { & az rest --resource $ado -m GET -u $base --url-parameters type=azurerm includeDetails=true api-version=7.1 -o json } | Out-String
if ($LASTEXITCODE -ne 0) { throw "Could not list service connections: $(($raw.Trim() -split "\r?\n")[-1])" }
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
$from, $to = 'ServicePrincipal', 'WorkloadIdentityFederation'; if ($Back) { $from, $to = $to, $from }
if ($c.authorization.scheme -ne $from) { throw "'$Convert' signs in with $($c.authorization.scheme), not $from; nothing to convert." }
if ($c.data.creationMode -ne 'Automatic') { throw "'$Convert' was created by hand: add the federated credential yourself (guide G8)." }
if (@($c.serviceEndpointProjectReferences).Count -gt 1) { throw "'$Convert' is shared by several projects: stop sharing it first (guide G8)." }
if (-not $PSCmdlet.ShouldProcess($Convert, "convert from $from to $to")) { return }
$c.authorization.scheme = $to
$c.data.PSObject.Properties.Remove('revertSchemeDeadline')
$tmp = [IO.Path]::GetTempFileName()
try {
    [IO.File]::WriteAllText($tmp, ($c | ConvertTo-Json -Depth 10))      # a file avoids PS 5.1 breaking the quotes
    $o = Invoke-Native { & az rest --resource $ado -m PUT -u "$base/$($c.id)" --url-parameters operation=ConvertAuthenticationScheme api-version=7.1 --headers 'content-type=application/json' -b "@$tmp" -o json } | Out-String
    if ($LASTEXITCODE -ne 0) { throw "Conversion failed: $o" }
} finally { Remove-Item $tmp -Force }
$sw = [Diagnostics.Stopwatch]::StartNew()
do {
    Start-Sleep 5
    $n = (Invoke-Native { & az rest --resource $ado -m GET -u "$base/$($c.id)" --url-parameters api-version=7.1 -o json } | Out-String) | ConvertFrom-Json
} until ($n.authorization.scheme -eq $to -or $sw.Elapsed.TotalMinutes -gt 3)
if ($n.authorization.scheme -ne $to) { throw "Accepted, but '$Convert' still signs in with $($n.authorization.scheme) after 3 minutes. Don't delete the secret." }
$took = [int]$sw.Elapsed.TotalSeconds
if ($Back) { Write-Ok "$Convert is back on its secret (after $took seconds)."; return }
Write-Ok "$Convert now signs in with federation (after $took seconds). You can go back until $($n.data.revertSchemeDeadline)."
Write-Note 'Run azure-pipelines/smoke-test.yml. When it is green, delete the old secret from the app registration.'
