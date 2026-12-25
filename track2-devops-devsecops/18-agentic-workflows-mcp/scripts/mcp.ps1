<#
.SYNOPSIS
    T2·18 Step 4 · asks two real MCP servers: which tools would you give an AI? Reads only.
#>
[CmdletBinding()]
param()
. (Join-Path $PSScriptRoot '..\..\_common\GitHubLab.ps1')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab $PSScriptRoot; $tool = Join-Path $LabRoot 'tools\mcp-tools.mjs'
function Get-Tools([string] $Url, $Headers) {
    $env:MCP_URL = $Url; $env:MCP_HEADERS = ConvertTo-Json -InputObject $Headers -Compress
    $o = @(Invoke-Native { & node $tool } | Where-Object { $_ -match '^\{"server"' })[0]; if (-not $o) { throw 'the MCP server did not answer' }
    return $o | ConvertFrom-Json
}
$out = @()
try {
    Write-Step '4' 'GitHub MCP server, toolset "issues"'
    $env:MCP_TOKEN = (Invoke-Native { & gh auth token }).Trim()
    foreach ($u in 'https://api.githubcopilot.com/mcp/x/issues', (Get-Content (Join-Path $LabRoot 'mcp\github.json') -Raw | ConvertFrom-Json).url) {
        $r = Get-Tools $u @{}; $out += [pscustomobject]@{ server = 'github'; readonly = $u -like '*/readonly'; tools = @($r.tools.name) }
        Write-Host "  $($u -replace '^https://api.githubcopilot.com', '…') → $($r.tools.Count) tools`n      $(@($r.tools.name | Sort-Object) -join ', ')"
    }
    Write-Step '4' 'Azure DevOps MCP server'
    $env:MCP_TOKEN = Get-AdoToken 'https://mcp.dev.azure.com/.default'
    $url = (Get-Content (Join-Path $LabRoot 'mcp\azure-devops.json') -Raw | ConvertFrom-Json).url.Replace('<your-azure-devops-org>', $cfg.AdoOrg)
    foreach ($h in @{}, @{ 'X-MCP-Toolsets' = 'wit' }, @{ 'X-MCP-Toolsets' = 'wit'; 'X-MCP-Readonly' = 'true' }) {
        $r = Get-Tools $url $h; $out += [pscustomobject]@{ server = 'azure-devops'; readonly = $h.ContainsKey('X-MCP-Readonly'); all = $h.Count -eq 0; tools = @($r.tools.name) }
        Write-Host "  $(if ($h.Count) { ($h.GetEnumerator() | Sort-Object Name -Descending | ForEach-Object { "$($_.Name): $($_.Value)" }) -join ' + ' } else { 'no headers' }) → $($r.tools.Count) tools$(if ($h.Count) { "`n      $(@($r.tools.name | Sort-Object) -join ', ')" })"
    }
} finally { $env:MCP_TOKEN = $null; $env:MCP_URL = $null; $env:MCP_HEADERS = $null }
Save-State $cfg 'mcp.json' $out
