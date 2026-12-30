<#
.SYNOPSIS
    T1·21 · Step 0b · Makes the two lab groups and uploads the made-up salary file. Run plant-site.ps1 first.
    Graph scopes: Group.ReadWrite.All, Sites.ReadWrite.All. Sign in as the operator.
#>
[CmdletBinding(SupportsShouldProcess)] param()
. "$PSScriptRoot\common.ps1"
$cfg = Import-LabConfig
Connect-LabGraph $cfg -Scopes 'Group.ReadWrite.All', 'Sites.ReadWrite.All' -ExpectUser $cfg.OperatorUpn
$g = 'https://graph.microsoft.com/v1.0'

foreach ($pair in @('PayrollGroup', 'PayrollGroupId'), @('PilotGroup', 'PilotGroupId')) {
    $name = $cfg[$pair[0]]
    $found = @((Invoke-MgGraphRequest -Method GET -Uri "$g/groups?`$filter=displayName eq '$name'&`$select=id,displayName").value)
    if ($found.Count -gt 1) { throw "More than one group is called '$name'. Stopped." }
    if ($found.Count) { Set-LabState $pair[1] $found[0].id; "found    $name"; continue }
    if ($PSCmdlet.ShouldProcess($name, 'Create security group')) {
        $new = Invoke-MgGraphRequest -Method POST -Uri "$g/groups" -Body @{ displayName = $name; mailEnabled = $false; securityEnabled = $true; mailNickname = ($name -replace '[^A-Za-z0-9]', '') }
        Set-LabState $pair[1] $new.id; "created  $name (empty: add nobody real)"
    }
}
if ($PSCmdlet.ShouldProcess($cfg.FileName, 'Upload the made-up salary file')) {
    $file = Join-Path $script:LabRoot "samples\$($cfg.FileName)"
    $site = Invoke-MgGraphRequest -Method GET -Uri "$g/sites/$($cfg.TenantName).sharepoint.com:/sites/$($cfg.SitePath)"
    $null = Invoke-MgGraphRequest -Method PUT -Uri "$g/sites/$($site.id)/drive/root:/$($cfg.FileName):/content" -InputFilePath $file -ContentType 'text/csv'
    Set-LabState 'SiteId' $site.id
    "uploaded $($cfg.FileName)"
}
