<#
.SYNOPSIS
    T1·20 · Builds the solution, step by step. The step numbers match guide/click-through.md.
.DESCRIPTION
    SAFE BY DEFAULT: retention policies have no simulation mode, so they are created SWITCHED OFF. Auto-label policies are
    created in simulation. -Enforce switches the retention policies on, for the pilot only. Auto-labelling stays in simulation.
    -WhatIf shows every change and makes none.
    -ChatOnly only updates the client chat policy (used by break-it.md).
    Role: Compliance Administrator.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Enforce, [switch] $ChatOnly)
. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if ($cfg.ClientChatAction -notin 'KeepAndDelete', 'Delete') { throw "config: ClientChatAction must be 'KeepAndDelete' or 'Delete'." }
Connect-LabPurview -Config $cfg
$scope = Get-LabName Scope

function Set-LabPolicy {
    # One retention policy plus its one rule, on the adaptive scope. Creates it, or brings it back in line with config.
    [CmdletBinding(SupportsShouldProcess)]
    param([string] $Name, [string] $Applications, [string] $Action, [int] $Days, [switch] $App)
    $type = if ($App) { 'AppPolicy' } else { 'Policy' }
    $p = Get-Exact -Type $type -Name $Name
    if (-not $p) {
        Invoke-Change "Create policy '$Name' (on: $Enforce)" {
            $a = @{ Name = $Name; Applications = $Applications; AdaptiveScopeLocation = $scope; Enabled = [bool] $Enforce }
            if ($App) { New-AppRetentionCompliancePolicy @a } else { New-RetentionCompliancePolicy @a }
        }
    }
    elseif ($Enforce -and -not $p.Enabled) {
        Invoke-Change "Switch on '$Name'" { if ($App) { Set-AppRetentionCompliancePolicy -Identity $Name -Enabled $true } else { Set-RetentionCompliancePolicy -Identity $Name -Enabled $true } }
    }
    $rule = if ($p) { Get-PolicyRule -Policy $p -App:$App }
    $r = @{ RetentionComplianceAction = $Action; RetentionDuration = $Days }
    if (-not $rule) {
        Invoke-Change "Add its rule: $Action, $Days days" { if ($App) { New-AppRetentionComplianceRule -Name "$Name rule" -Policy $Name @r } else { New-RetentionComplianceRule -Name "$Name rule" -Policy $Name -ExpirationDateOption CreationAgeInDays @r } }
    }
    elseif ("$($rule.RetentionComplianceAction)" -ne $Action -or (ConvertTo-Days $rule.RetentionDuration) -ne $Days) {
        Invoke-Change "Change the rule of '$Name' to: $Action, $Days days" { if ($App) { Set-AppRetentionComplianceRule -Identity $rule.Name @r } else { Set-RetentionComplianceRule -Identity $rule.Name @r } }
    }
    else { Write-Host "  same  $Name" }
}

if ($ChatOnly) {
    if (-not (Get-Exact -Type AppPolicy -Name (Get-LabName ChatPolicy))) { throw 'The client chat policy is not there yet. Run deploy.ps1 first.' }
    Set-LabPolicy -Name (Get-LabName ChatPolicy) -Applications $script:TeamsChatApp -Action $cfg.ClientChatAction -Days $cfg.ClientDays -App
    return
}

Write-Host 'Step 1 · Adaptive scope'
if (-not (Get-Exact -Type Scope -Name $scope)) {
    # -RawQuery, not -FilterConditions: module 3.11.1 on PowerShell 5.1 fails on both ways of writing one condition. Seen live 2026-12-30.
    Invoke-Change "Create scope '$scope' (Department = $($cfg.Department))" {
        # The service can answer with an error after it has made the scope. So look before calling it a failure.
        try { New-AdaptiveScope -Name $scope -LocationType User -RawQuery "Department -eq '$($cfg.Department.Replace("'", "''"))'" }
        catch { $why = $_; Start-Sleep 5; if (-not (Get-Exact -Type Scope -Name $scope)) { throw $why }; Write-Host "  note  the service returned an error, but the scope is there" }
    }
}

Write-Host 'Step 2 · Retention policies: client chats and client email'
Set-LabPolicy -Name (Get-LabName ChatPolicy)  -Applications $script:TeamsChatApp -Action $cfg.ClientChatAction -Days $cfg.ClientDays -App
Set-LabPolicy -Name (Get-LabName EmailPolicy) -Applications 'User:Exchange' -Action 'KeepAndDelete' -Days $cfg.ClientDays

Write-Host 'Step 3 · Retention labels, published to the pilot'
$client = Get-LabName ClientLabel; $marketing = Get-LabName MarketingLabel
if (-not (Get-Exact -Type Label -Name $client)) {
    Invoke-Change "Create label '$client' with a disposition review" { New-ComplianceTag -Name $client -RetentionAction KeepAndDelete -RetentionDuration $cfg.ClientDays -RetentionType CreationAgeInDays -ReviewerEmail $cfg.ReviewerUpn }
}
if (-not (Get-Exact -Type Label -Name $marketing)) {
    Invoke-Change "Create label '$marketing'" { New-ComplianceTag -Name $marketing -RetentionAction Delete -RetentionDuration $cfg.MarketingDays -RetentionType CreationAgeInDays }
}
$publish = Get-LabName PublishPolicy
$pp = Get-Exact -Type Policy -Name $publish
if (-not $pp) { Invoke-Change "Create label policy '$publish' (one mailbox, one site)" { New-RetentionCompliancePolicy -Name $publish -ExchangeLocation $cfg.PilotMailbox -SharePointLocation $cfg.PilotSite } }
$published = if ($pp) { @(Get-RetentionComplianceRule -Policy $publish).PublishComplianceTag -join ',' } else { '' }
foreach ($l in $client, $marketing) {      # one rule per label, as in Microsoft's own bulk script
    if ($published -notlike "*$l*") { Invoke-Change "Publish label '$l'" { New-RetentionComplianceRule -Policy $publish -PublishComplianceTag $l } }
}

Write-Host 'Step 4 · Auto-apply labels, in simulation'
$auto = @(
    @{ Name = Get-LabName AutoMarketing; Label = $marketing; Condition = @{ ContentMatchQuery = $cfg.MarketingQuery } }
    @{ Name = Get-LabName AutoClient;    Label = $client;    Condition = @{ ContentContainsSensitiveInformation = @(@{ Name = $cfg.ClientSit; minCount = '1' }) } }
)
foreach ($a in $auto) {
    $p = Get-Exact -Type Policy -Name $a.Name
    if (-not $p) { Invoke-Change "Create auto-label policy '$($a.Name)' in simulation (one site)" { New-RetentionCompliancePolicy -Name $a.Name -SharePointLocation $cfg.PilotSite -IsSimulation } }
    if (-not $p -or -not (Get-PolicyRule -Policy $p)) {
        $c = $a.Condition
        Invoke-Change "Add its rule and start the simulation" { New-RetentionComplianceRule -Policy $a.Name -ApplyComplianceTag $a.Label @c; Set-RetentionCompliancePolicy -Identity $a.Name -StartSimulation $true }
    }
}

Write-Host 'Step 5 · Copilot prompts and responses'
if ($cfg.EnableCopilotPolicy) { Set-LabPolicy -Name (Get-LabName CopilotPolicy) -Applications $script:CopilotApps -Action 'KeepAndDelete' -Days $cfg.ClientDays -App }
else { Write-Host '  off   EnableCopilotPolicy is $false in config' }

Write-Host "`nNext: .\verify.ps1. The scope can take up to 5 days to fill, and policies up to 7 days to apply."
