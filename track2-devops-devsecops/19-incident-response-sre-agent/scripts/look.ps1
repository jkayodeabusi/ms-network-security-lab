<#
.SYNOPSIS
    T2·19 Step 4 · asks the five questions in kql/. Reads only.
#>
[CmdletBinding()]
param([string] $Only = '*')
. (Join-Path $PSScriptRoot 'lab.ps1')
$cfg = Start-Lab
foreach ($f in Get-ChildItem (Join-Path $LabRoot "repos\$($cfg.Repo)\kql") -Filter "$Only.kql" | Sort-Object Name) {
    $q = [IO.File]::ReadAllText($f.FullName); Write-Step '4' ($f.BaseName + '  ' + ($q -split "`n")[0].Trim())
    $rows = @(Invoke-Kql $cfg $q); Save-State $cfg "kql-$($f.BaseName).json" $rows
    if ($f.BaseName -like '1-*') { $rows = @($rows | Select-Object -Last 22) }; if ($f.BaseName -like '5-*' -and $rows.Count -gt 12) { $more = $rows.Count - 12; $rows = $rows[0..11] } else { $more = 0 }
    ($rows | Format-Table -AutoSize | Out-String -Width 160).Trim("`r", "`n") | Write-Host; if ($more) { Write-Host "… and $more more rows" }
}
