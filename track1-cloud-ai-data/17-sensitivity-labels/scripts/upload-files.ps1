<#
.SYNOPSIS
    T1·17 · Puts the sample files on the trial site and labels the site. Run it AFTER deploy.ps1 and the list upload.
.DESCRIPTION
    The order matters: a new information type doesn't re-read files that were already there and haven't changed.
    -Seed also uploads the files for the trainable classifier (sample-data/make_samples.py --seed state/seed).
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Seed, [string] $ContainerLabelId)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
$co = Get-Company
if (-not $PSCmdlet.ShouldProcess($Names.SiteGroup, 'upload sample files')) { return }
Connect-LabGraph -Config $cfg
function Send-File { param([IO.FileInfo] $File, [string] $Folder)
    $path = [Uri]::EscapeDataString($File.Name); if ($Folder) { $path = "$Folder/$path" }
    Invoke-MgGraphRequest -Method PUT -Uri "https://graph.microsoft.com/v1.0/sites/$($co.SiteId)/drive/root:/$path`:/content" -InputFilePath $File.FullName `
        -ContentType 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' | Out-Null
}
$files = @(Get-ChildItem (Join-Path $script:LabRoot 'sample-data/files') -Filter *.docx)
foreach ($f in $files) { Send-File $f; Write-Host "  uploaded: $($f.Name)" }
if ($Seed) {
    foreach ($d in 'formulation', 'other') {
        $s = @(Get-ChildItem (Join-Path $script:StateDir "seed/$d") -Filter *.docx)
        foreach ($f in $s) { Send-File $f "classifier-$d" }
        Write-Host "  uploaded: $($s.Count) files to classifier-$d"
    }
}
if ($ContainerLabelId) {
    Invoke-Graph -Method PATCH -Path "groups/$($co.SiteGroupId)" -Body @{ assignedLabels = @(@{ labelId = $ContainerLabelId }) } | Out-Null
    Write-Host "  site labelled: $($Names.Container)"
} else { Write-Host '  Site not labelled. Run again with -ContainerLabelId (verify.ps1 prints it), or do guide Step 5.' }
