<#
.SYNOPSIS
    T1·14 · tries the three things the controls should refuse, and says what happened.
.DESCRIPTION
    A server-side dry run: the cluster's admission controls judge the pod, and nothing is created.
    -Run creates the privileged pod for real (only sleeps, deleted after), for the break-it on camera.
#>
param([switch] $Run)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Set-LabSubscription $cfg

function Show([string] $What, $r) {
    $verdict = if ($r.Code -ne 0 -and $r.Log -match 'denied the request') { 'DENIED' } elseif ($r.Code -eq 0) { 'ADMITTED' } else { 'ERROR' }
    Write-Host "`n$What -> $verdict"; Write-Host $r.Log
}
$dry = if ($Run) { '' } else { ' --dry-run=server' }
Show 'Privileged pod with the node disk' (Invoke-Kube $cfg "kubectl apply -f bad-pod.yaml$dry" (Expand-Manifest 'bad-pod.yaml'))
if ($Run) {
    Show 'Reading the node from inside the pod' (Invoke-Kube $cfg 'bash read-node.sh' (Expand-Manifest 'read-node.sh'))
    $null = Invoke-Kube $cfg 'kubectl delete pod bad-pod --ignore-not-found'
}
Show 'Image from a public registry' (Invoke-Kube $cfg 'kubectl apply -f public-image-pod.yaml --dry-run=server' (Expand-Manifest 'public-image-pod.yaml'))
$r = Invoke-Kube $cfg 'bash probe.sh' (Expand-Manifest 'probe.sh' @{ REGISTRY = (Get-LabOutputs).loginServer })
Write-Host "`nA call to the model server from an unapproved namespace -> $(if ($r.Log -match '(?m)^REACHED') { 'REACHED' } else { 'BLOCKED' })"
Write-Host $r.Log
