<# The firewall table's tier and retention.
   -Design Expensive : analytics tier for two years (the mistake). Reversible at any time.
   -Design Lake      : data lake tier only, two years. A table plan can change once a week. #>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)][ValidateSet('Expensive','Lake')][string]$Design)
. "$PSScriptRoot\common.ps1"
$days = $Config.RetentionDays
$props = if ($Design -eq 'Expensive') {
    @{ plan = 'Analytics'; retentionInDays = $days; totalRetentionInDays = $days }
} else {
    @{ plan = 'Auxiliary'; totalRetentionInDays = $days }   # Auxiliary is the API name of the lake plan
}
$body = Join-Path $StateDir 'table-body.json'
@{ properties = $props } | ConvertTo-Json -Depth 4 | Set-Content $body -Encoding ascii
if ($PSCmdlet.ShouldProcess('CommonSecurityLog', "set $Design design")) {
    Invoke-Az rest --method patch --url (Get-TableUrl 'CommonSecurityLog') --body "@$body" -o none
    "CommonSecurityLog: $Design design requested. Check with verify.ps1."
}
