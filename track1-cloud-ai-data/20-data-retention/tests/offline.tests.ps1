<#
.SYNOPSIS
    T1·20 · Offline tests. No sign-in and no tenant: the Purview cmdlets are replaced by a small in-memory stand-in.
    This proves the scripts' own logic. It does NOT prove how Microsoft 365 behaves: only a live run does.
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$scripts = Join-Path $root 'scripts'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("t120-" + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory $tmp | Out-Null
$env:T120_CONFIG_LOCAL = Join-Path $tmp 'local.psd1'
$global:Fails = 0; $global:Count = 0
function Assert { param([string] $What, $Ok) $global:Count++; if ($Ok) { "OK    $What" } else { $global:Fails++; "FAIL  $What" } }
function Set-Local { param([string] $Extra = '')
    "@{ TenantId='test-tenant'; OperatorUpn='admin@example.com'; PilotMailbox='adviser@example.com'; PilotSite='https://example.sharepoint.com/sites/pilot'; ReviewerUpn='reviewer@example.com'; $Extra }" | Set-Content $env:T120_CONFIG_LOCAL -Encoding utf8 }

# ── The stand-in tenant ─────────────────────────────────────────────────────
function global:Reset-Fake { $global:T = @{ Pol = @(); App = @(); Rule = @(); AppRule = @(); Tag = @(); Scope = @(); Members = @(); Writes = 0; Conn = $null } }
function global:Get-ConnectionInformation { $global:T.Conn }
function global:Connect-IPPSSession { param($UserPrincipalName, [switch] $EnableSearchOnlySession, [switch] $DisableWAM, $ShowBanner)
    if (-not $EnableSearchOnlySession) { throw 'needs -EnableSearchOnlySession' }
    $global:T.Conn = [pscustomobject]@{ State = 'Connected'; IsEopSession = $true; TenantID = 'test-tenant'; UserPrincipalName = $UserPrincipalName } }
function global:New-FakePolicy { param($Store, $B)
    $global:T.Writes++
    if ($B.AdaptiveScopeLocation -and -not ($global:T.Scope | Where-Object Name -eq $B.AdaptiveScopeLocation)) { throw 'no such scope' }
    $o = [pscustomobject]@{ Name = $B.Name; Enabled = $(if ($B.ContainsKey('Enabled')) { $B.Enabled } else { $true }); Applications = $B.Applications; ExchangeLocation = $B.ExchangeLocation; ExchangeLocationException = $null
        SharePointLocation = $B.SharePointLocation; SharePointLocationException = $null; TeamsChatLocation = $B.TeamsChatLocation; TeamsChatLocationException = $null; AdaptiveScopeLocation = $B.AdaptiveScopeLocation; Simulation = [bool] $B.IsSimulation }
    $global:T[$Store] += $o; $o }
function global:New-RetentionCompliancePolicy { param($Name, $Applications, $AdaptiveScopeLocation, $Enabled, $ExchangeLocation, $SharePointLocation, $TeamsChatLocation, [switch] $IsSimulation) New-FakePolicy 'Pol' $PSBoundParameters }
function global:New-AppRetentionCompliancePolicy { param($Name, $Applications, $AdaptiveScopeLocation, $Enabled, $ExchangeLocation) New-FakePolicy 'App' $PSBoundParameters }
# Like the real cmdlet: a name that doesn't exist returns everything.
function global:Get-RetentionCompliancePolicy { param($Identity, [switch] $DistributionDetail) $h = @($global:T.Pol | Where-Object Name -eq $Identity); if ($h.Count) { $h } else { $global:T.Pol } }
# Without -DistributionDetail the real one leaves out who a policy covers (seen live).
function global:Get-AppRetentionCompliancePolicy { param($Identity, [switch] $DistributionDetail) $h = @($global:T.App | Where-Object Name -eq $Identity); if (-not $h.Count) { $h = $global:T.App }
    if ($DistributionDetail) { $h } else { $h | Select-Object *, @{ n = 'x'; e = { 1 } } -ExcludeProperty ExchangeLocation, AdaptiveScopeLocation } }
function global:Set-RetentionCompliancePolicy { param($Identity, $Enabled, $StartSimulation) $global:T.Writes++; $p = $global:T.Pol | Where-Object Name -eq $Identity; if ($null -ne $Enabled) { $p.Enabled = $Enabled } }
function global:Set-AppRetentionCompliancePolicy { param($Identity, $Enabled) $global:T.Writes++; ($global:T.App | Where-Object Name -eq $Identity).Enabled = $Enabled }
function global:Remove-RetentionCompliancePolicy { param($Identity, $Confirm) $global:T.Writes++; $global:T.Pol = @($global:T.Pol | Where-Object Name -ne $Identity); $global:T.Rule = @($global:T.Rule | Where-Object Policy -ne $Identity) }
function global:Remove-AppRetentionCompliancePolicy { param($Identity, $Confirm) $global:T.Writes++; $global:T.App = @($global:T.App | Where-Object Name -ne $Identity); $global:T.AppRule = @($global:T.AppRule | Where-Object Policy -ne $Identity) }
function global:New-RetentionComplianceRule { param($Name, $Policy, $RetentionComplianceAction, $RetentionDuration, $ExpirationDateOption, $PublishComplianceTag, $ApplyComplianceTag, $ContentMatchQuery, $ContentContainsSensitiveInformation)
    $global:T.Writes++; if (-not $Name) { $Name = [guid]::NewGuid().ToString() }
    $global:T.Rule += [pscustomobject]@{ Name = $Name; Policy = $Policy; RetentionComplianceAction = $RetentionComplianceAction; RetentionDuration = "$RetentionDuration"; PublishComplianceTag = $PublishComplianceTag; ApplyComplianceTag = $ApplyComplianceTag } }
function global:New-AppRetentionComplianceRule { param($Name, $Policy, $RetentionComplianceAction, $RetentionDuration) $global:T.Writes++
    $global:T.AppRule += [pscustomobject]@{ Name = $Name; Policy = $Policy; RetentionComplianceAction = $RetentionComplianceAction; RetentionDuration = "$RetentionDuration"; PublishComplianceTag = $null; ApplyComplianceTag = $null } }
function global:Get-RetentionComplianceRule { param($Policy) $global:T.Rule | Where-Object Policy -eq $Policy }
function global:Get-AppRetentionComplianceRule { param($Policy) $global:T.AppRule | Where-Object Policy -eq $Policy }
function global:Set-AppRetentionComplianceRule { param($Identity, $RetentionComplianceAction, $RetentionDuration) $global:T.Writes++; $r = $global:T.AppRule | Where-Object Name -eq $Identity; $r.RetentionComplianceAction = $RetentionComplianceAction; $r.RetentionDuration = "$RetentionDuration" }
function global:Set-RetentionComplianceRule { param($Identity, $RetentionComplianceAction, $RetentionDuration) $global:T.Writes++; $r = $global:T.Rule | Where-Object Name -eq $Identity; $r.RetentionComplianceAction = $RetentionComplianceAction; $r.RetentionDuration = "$RetentionDuration" }
function global:New-ComplianceTag { param($Name, $RetentionAction, $RetentionDuration, $RetentionType, $ReviewerEmail) $global:T.Writes++; $global:T.Tag += [pscustomobject]@{ Name = $Name; RetentionAction = $RetentionAction; RetentionDuration = "$RetentionDuration"; ReviewerEmail = $ReviewerEmail } }
function global:Get-ComplianceTag { $global:T.Tag }
function global:Remove-ComplianceTag { param($Identity, $Confirm) $global:T.Writes++; if ($global:T.Rule | Where-Object { $_.ApplyComplianceTag -eq $Identity -or "$($_.PublishComplianceTag)" -like "*$Identity*" }) { throw 'label is in a policy' }; $global:T.Tag = @($global:T.Tag | Where-Object Name -ne $Identity) }
function global:New-AdaptiveScope { param($Name, $LocationType, $RawQuery) if ($RawQuery -ne "Department -eq 'Client Advice'") { throw 'wrong query' }; $global:T.Writes++; $global:T.Scope += [pscustomobject]@{ Name = $Name }; if ($global:T.NoisyScope) { throw 'cast error after creating it' } }
function global:Get-AdaptiveScope { $global:T.Scope }
function global:Get-AdaptiveScopeMembers { param($Identity) if (-not $global:T.Members.Count) { throw 'server error, as seen live on a new scope' }; $global:T.Members }
function global:Remove-AdaptiveScope { param($Identity, $Confirm) $global:T.Writes++; if (($global:T.Pol + $global:T.App) | Where-Object AdaptiveScopeLocation -eq $Identity) { throw 'scope is in use' }; $global:T.Scope = @($global:T.Scope | Where-Object Name -ne $Identity) }
function global:Fill-Scope { $global:T.Members = @([pscustomobject]@{ TotalCount = 1; IsLastPage = $true }, [pscustomobject]@{ Name = 'adviser@example.com'; State = 'Added' }) }

function Run { param([string] $Script, [hashtable] $P = @{}) $global:LASTEXITCODE = 0; $o = (& (Join-Path $scripts $Script) @P *>&1 | Out-String -Width 220); [pscustomobject]@{ Text = $o; Exit = $global:LASTEXITCODE } }
function Get-FailLines { param([string] $Text) @($Text -split "`r?`n" | Where-Object { $_ -match '^\s*\d+\s+FAIL\s' }) }

try {
    . (Join-Path $scripts 'common.ps1')
    '## The principles of retention, against the worked examples on Microsoft Learn'
    function S { param($Name, $Action, $Years, $Kind = 'Policy', $Scoped = $true) [pscustomobject]@{ Name = $Name; Action = $Action; Days = $Years * 365.0; Kind = $Kind; Scoped = $Scoped } }
    function Y { param($List) $r = Resolve-Retention -Setting $List; '{0}/{1}' -f ($r.KeptForDays / 365), ($r.DeletedAfterDays / 365) }
    Assert 'Principle 1: policy deletes at 3, label keeps 5 then goes at 5' ((Y @((S a Delete 3), (S b KeepAndDelete 5 Label))) -eq '5/5')
    Assert 'Principle 2: keep 5 and keep 10 = 10' ((Resolve-Retention @((S a Keep 5), (S b Keep 10))).KeptForDays -eq 3650)
    Assert 'Principle 3 label 1: policies delete 5 and 10, label deletes 7 = 7' ((Y @((S a Delete 5), (S b Delete 10), (S c Delete 7 Label))) -eq '0/7')
    Assert 'Principle 3 label 2: policy keeps 10, label deletes 7 = 10' ((Y @((S a Keep 10), (S c Delete 7 Label))) -eq '10/10')
    Assert 'Principle 3 policies: org-wide deletes 10, scoped deletes 5 = 5' ((Y @((S a Delete 10 Policy $false), (S b Delete 5))) -eq '0/5')
    Assert 'Principle 3 policies: a longer scoped delete still beats a shorter org-wide one' ((Y @((S a Delete 3 Policy $false), (S b Delete 8))) -eq '0/8')
    Assert 'Principle 4: scoped 10 and scoped 7 = 7' ((Y @((S a Delete 10), (S b Delete 7))) -eq '0/7')
    Assert 'Combined 1: delete 5, keep+delete 3, label keeps 7 = 7/7' ((Y @((S a Delete 5), (S b KeepAndDelete 3), (S c Keep 7 Label))) -eq '7/7')
    Assert 'Combined 2: org-wide delete 10, scoped keep+delete 5, label keep+delete 3 = 5/5' ((Y @((S a Delete 10 Policy $false), (S b KeepAndDelete 5), (S c KeepAndDelete 3 Label))) -eq '5/5')
    Assert 'Nothing applies: kept 0, never deleted' ((Resolve-Retention @()).DeletedAfterDays -eq [double]::PositiveInfinity)
    $threw = $false; try { Resolve-Retention @([pscustomobject]@{ Name = 'x'; Action = ''; Days = $null; Kind = 'Policy'; Scoped = $true }) } catch { $threw = $true }
    Assert 'A setting it cannot read stops it, instead of a guess' $threw

    '## A cmdlet in a module that only prints its error'
    $mod = New-Module -Name FakeExo -ScriptBlock { function New-RetentionComplianceFake { [CmdletBinding()] param() Write-Error 'refused'; 'went on' } } | Import-Module -PassThru
    $threw = $false; try { Invoke-Change 'test' { New-RetentionComplianceFake } 6>$null } catch { $threw = $true }
    Assert 'A refused change stops the script' $threw
    Remove-Module $mod

    '## Config guards'
    Reset-Fake; Set-Local "PilotMailbox='All'".Replace("PilotMailbox", "Prefix='T1-20'; ClientSit")   # keeps a valid file; next line breaks it on purpose
    (Get-Content $env:T120_CONFIG_LOCAL -Raw).Replace('adviser@example.com', 'All') | Set-Content $env:T120_CONFIG_LOCAL -Encoding utf8
    $threw = $false; try { Run 'deploy.ps1' | Out-Null } catch { $threw = $true }
    Assert 'PilotMailbox = All is refused, nothing written' ($threw -and $global:T.Writes -eq 0)
    Set-Local

    '## Dry run'
    Reset-Fake; Run 'plant-before.ps1' @{ WhatIf = $true } | Out-Null; Run 'deploy.ps1' @{ WhatIf = $true; Enforce = $true } | Out-Null
    Assert '-WhatIf writes nothing' ($global:T.Writes -eq 0)

    '## Before'
    Run 'plant-before.ps1' | Out-Null
    $f = Run 'find-policies.ps1'; Assert 'find-policies flags the old policy' ($f.Text -match 'Old Teams cleanup.*DELETES ONLY')
    $v = Run 'verify.ps1'; Assert 'verify fails before the fix' ($v.Exit -eq 1 -and $v.Text -match 'Teams chat is kept')

    '## Deploy'
    $global:T.NoisyScope = $true      # as seen live: created, but answers with an error
    Run 'deploy.ps1' | Out-Null
    Assert 'Retention policies start switched off' (-not (($global:T.App + @($global:T.Pol | Where-Object AdaptiveScopeLocation)) | Where-Object Enabled))
    Assert 'Auto-label policies are in simulation' (@($global:T.Pol | Where-Object Simulation).Count -eq 2)
    Assert 'Every static location is the pilot, never All' (-not (($global:T.Pol + $global:T.App) | Where-Object { "$($_.ExchangeLocation)$($_.SharePointLocation)" -match 'All' }))
    $v = Run 'verify.ps1'; Assert 'Scope still empty: 0 FAIL, and a WARN says so' ($v.Exit -eq 0 -and $v.Text -match 'WARN\s+The pilot adviser')
    Assert 'Policies that are off never count as a PASS' ($v.Text -match 'WARN\s+Teams chat is kept' -and $v.Text -notmatch 'PASS\s+Teams chat is kept')
    Assert 'Each label is published by its own rule' (@($global:T.Rule | Where-Object PublishComplianceTag).Count -eq 2)
    Fill-Scope
    $w = $global:T.Writes; Run 'deploy.ps1' | Out-Null; Assert 'A second run changes nothing' ($global:T.Writes -eq $w)
    Run 'deploy.ps1' @{ Enforce = $true } | Out-Null; Run 'plant-before.ps1' @{ Enforce = $true } | Out-Null
    Assert '-Enforce switches the policies on' (-not (($global:T.App + $global:T.Pol) | Where-Object { -not $_.Enabled }))
    Assert '-Enforce leaves auto-labelling in simulation' (@($global:T.Pol | Where-Object Simulation).Count -eq 2)
    $v = Run 'verify.ps1'; Assert 'verify: 0 FAIL' ($v.Exit -eq 0); $global:Good = $v.Text
    Assert 'On and covering the pilot: PASS for chats and email' ($v.Text -match 'PASS\s+Teams chat is kept' -and $v.Text -match 'PASS\s+Email is kept')
    $keep = $global:T.Members; $global:T.Members = @()
    $v = Run 'verify.ps1'; Assert 'On, but the scope cannot be read: WARN, not PASS' ($v.Exit -eq 0 -and $v.Text -match 'WARN\s+Email is kept' -and $v.Text -notmatch 'PASS\s+Email is kept')
    $global:T.Members = $keep
    ($global:T.App | Where-Object Name -eq 'T1-20 Old Teams cleanup').Enabled = $false
    $v = Run 'verify.ps1'; Assert 'An old policy that is off does not hold back a PASS' ($v.Text -match 'PASS\s+Teams chat is kept')
    $p = Run 'precedence.ps1'; Assert 'Teams chat: seven years wins over the old delete' ($p.Text -match "Kept for:\s+2557 days" -and $p.Text -match "keeping beats deleting")

    '## Break it, then restore'
    Set-Local "ClientChatAction='Delete'"
    Run 'deploy.ps1' @{ ChatOnly = $true } | Out-Null
    $v = Run 'verify.ps1'; $bad = @(Get-FailLines $v.Text)
    Assert 'Exactly 1 FAIL' ($v.Exit -eq 1 -and $bad.Count -eq 1 -and $bad[0] -match 'Teams chat is kept')
    $p = Run 'precedence.ps1'; Assert 'The forgotten one-year policy now decides' ($p.Text -match "Deleted after: 365 days, by T1-20 Old Teams cleanup")
    Set-Local; Run 'deploy.ps1' @{ ChatOnly = $true } | Out-Null
    Assert 'Restore: 0 FAIL' ((Run 'verify.ps1').Exit -eq 0)

    '## A keep-everything policy on every site'
    New-RetentionCompliancePolicy -Name 'Someone else keeps all sites' -SharePointLocation 'All' | Out-Null
    New-RetentionComplianceRule -Name 'x' -Policy 'Someone else keeps all sites' -RetentionComplianceAction Keep -RetentionDuration 3650
    $v = Run 'verify.ps1'; Assert 'verify notices the marketing draft would be kept too long' ($v.Exit -eq 1 -and (Get-FailLines $v.Text) -match 'marketing draft')

    '## A policy that does not say who it covers'
    $global:T.App += [pscustomobject]@{ Name = 'Mystery'; Enabled = $true; Applications = 'User:TeamsChatUserInteractions' }
    New-AppRetentionComplianceRule -Name 'm' -Policy 'Mystery' -RetentionComplianceAction Delete -RetentionDuration 30
    Assert 'It counts as Unknown, never as No' ((Run 'precedence.ps1').Text -match 'Mystery\s+Delete\s+30.*Unknown')
    $global:T.App = @($global:T.App | Where-Object Name -ne 'Mystery')

    '## Teardown'
    $w = $global:T.Writes; Run 'teardown.ps1' @{ WhatIf = $true } | Out-Null; Assert '-WhatIf removes nothing' ($global:T.Writes -eq $w)
    Run 'teardown.ps1' | Out-Null
    Assert 'Lab objects are gone' (-not (($global:T.Pol + $global:T.App + $global:T.Tag + $global:T.Scope) | Where-Object { $_.Name -like 'T1-20*' }))
    Assert "Somebody else's policy is untouched" (@($global:T.Pol | Where-Object Name -eq 'Someone else keeps all sites').Count -eq 1)
}
finally { Remove-Item $tmp -Recurse -Force; Remove-Item Env:T120_CONFIG_LOCAL -ErrorAction SilentlyContinue }
"$($global:Count - $global:Fails) of $global:Count passed"
if ($global:Fails) { exit 1 }
