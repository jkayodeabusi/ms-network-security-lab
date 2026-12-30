<#
.SYNOPSIS
    T1·18 · Runs the real scripts against stand-in cmdlets held in memory. No sign-in, no tenant.
    It proves the scripts' logic. It does NOT prove that Microsoft's service accepts the calls: only a live run does.
.PARAMETER SyntaxDir
    Optional: a folder with Microsoft's reference pages saved as <cmdlet>.md. Every parameter we use is then checked against them.
#>
param([string] $SyntaxDir)
$ErrorActionPreference = 'Stop'
$work = Join-Path ([System.IO.Path]::GetTempPath()) "t118-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Path $work | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\scripts') $work -Recurse
$s = Join-Path $work 'scripts'
"@{ TenantDomain='lab.test'; OperatorUpn='admin@lab.test'; PilotUser='pilot@lab.test'; PartnerDomain='partner.test' }" | Set-Content (Join-Path $s 'config.local.psd1')

$global:Db = @{ Policy = @{}; Rule = @{}; Sit = @{}; Ome = @{}; Mail = @{} }; $global:Used = @{}; $global:Tenant = 'lab.test'
$global:GroupId = [guid]::NewGuid().ToString()
function global:Note { param($Cmd, $Bound) if (-not $global:Used[$Cmd]) { $global:Used[$Cmd] = @{} }; foreach ($k in $Bound.Keys) { $global:Used[$Cmd][$k] = 1 } }
function global:Start-Sleep { param($Seconds) }
function global:Get-ConnectionInformation { }
function global:Connect-ExchangeOnline { param($UserPrincipalName, [switch] $ShowBanner, [switch] $DisableWAM) }
function global:Connect-IPPSSession { param($UserPrincipalName, [switch] $ShowBanner, [switch] $DisableWAM) }
function global:Disconnect-ExchangeOnline { param([switch] $Confirm) }
function global:Get-AcceptedDomain { [pscustomobject]@{ DomainName = $global:Tenant } }
$global:Dry = $false
function global:Get-OrganizationConfig { [pscustomobject]@{ IsDehydrated = $global:Dry } }
function global:Get-IRMConfiguration { [pscustomobject]@{ AzureRMSLicensingEnabled = $true } }
function global:Get-PolicyConfig { [pscustomobject]@{ SiteGroups = (ConvertTo-Json -Compress @(@{ Name = 'Other'; Id = [guid]::NewGuid().ToString() }, @{ Name = 'Generative AI Websites'; Id = $global:GroupId })) } }
function global:Get-DlpSensitiveInformationType { $global:Db.Sit.Values }
function global:New-DlpSensitiveInformationTypeRulePackage { param([byte[]] $FileData, [switch] $Confirm) Note 'New-DlpSensitiveInformationTypeRulePackage' $PSBoundParameters
    $x = New-Object System.Xml.XmlDocument; $x.Load((New-Object System.IO.MemoryStream(, $FileData)))
    $name = $x.RulePackage.Rules.LocalizedStrings.Resource.Name.'#text'; $global:Db.Sit[$name] = [pscustomobject]@{ Name = $name; Pack = $x.RulePackage.RulePack.id; Regex = $x.RulePackage.Rules.Regex.'#text' } }
function global:Remove-DlpSensitiveInformationTypeRulePackage { param($Identity, [switch] $Confirm)
    if ($global:Db.Rule.Count) { throw 'in use' }; foreach ($k in @($global:Db.Sit.Keys)) { if ($global:Db.Sit[$k].Pack -eq $Identity) { $global:Db.Sit.Remove($k) } } }
$make = @'
function global:Get-{0} {{ $global:Db.{1}.Values }}
function global:New-{0} {{ $h = @{{}}; for ($i = 0; $i -lt $args.Count; $i += 2) {{ $h["$($args[$i])".Trim('-', ':')] = $args[$i + 1] }}; Note 'New-{0}' $h
    if ($h.Identity) {{ $h.Name = $h.Identity }}; if ($global:Db.{1}[$h.Name]) {{ throw "exists: $($h.Name)" }}; {2}
    $global:Db.{1}[$h.Name] = [pscustomobject]$h }}
function global:Set-{0} {{ $h = @{{}}; for ($i = 0; $i -lt $args.Count; $i += 2) {{ $h["$($args[$i])".Trim('-', ':')] = $args[$i + 1] }}; Note 'Set-{0}' $h
    $o = $global:Db.{1}[$h.Identity]; if (-not $o) {{ throw 'missing' }}; foreach ($k in $h.Keys) {{ if ($k -ne 'Identity') {{ $o | Add-Member NoteProperty $k $h[$k] -Force }} }} }}
function global:Remove-{0} {{ param($Identity, [switch] $Confirm) if (-not $global:Db.{1}[$Identity]) {{ throw 'missing' }}; $global:Db.{1}.Remove($Identity) }}
'@
foreach ($m in @('DlpCompliancePolicy', 'Policy', ''), @('DlpComplianceRule', 'Rule', 'if (-not $global:Db.Policy[$h.Policy]) { throw "no policy" }; if ($h.GenerateAlert -and $h.GenerateAlert -notmatch "@") { throw "alert needs an address" }'), @('OMEConfiguration', 'Ome', ''), @('TransportRule', 'Mail', '$h.State = "Enabled"')) {
    Invoke-Expression ($make -f $m[0], $m[1], $m[2])
}

$bad = 0
function Check { param([string] $What, $Ok) if ($Ok) { "OK    $What" } else { "FAIL  $What"; $script:bad++ } }
function Run { param([string] $File, [hashtable] $With = @{}) $global:LASTEXITCODE = 0; $o = & (Join-Path $s $File) @With *>&1 | ForEach-Object { "$_" }; return [pscustomobject]@{ Text = $o; Code = $LASTEXITCODE; Last = ($o | Select-Object -Last 1) } }
function Size { ($global:Db.Values | ForEach-Object { $_.Count } | Measure-Object -Sum).Sum }

try {
    $null = Run 'deploy.ps1' @{ WhatIf = $true };             Check 'deploy -WhatIf changes nothing' ((Size) -eq 0)
    $r = Run 'verify.ps1';                                   Check "verify on an empty tenant fails: $($r.Last)" ($r.Code -eq 1)
    $null = Run 'deploy.ps1';                                Check 'deploy makes 3 policies, 4 rules' ($Db.Policy.Count -eq 3 -and $Db.Rule.Count -eq 4)
    Check 'default is simulation everywhere' (-not @($Db.Policy.Values | Where-Object Mode -ne 'TestWithNotifications').Count -and $Db.Mail.Values.Mode -eq 'Audit')
    $r = Run 'verify.ps1';                                   Check "verify after deploy: $($r.Last)" ($r.Code -eq 0 -and $r.Last -match ' 0 FAIL · 4 WARN')
    $r = Run 'verify.ps1' @{ Enforced = $true };             Check "verify -Enforced sees the simulation: $($r.Last)" ($r.Code -eq 1 -and $r.Last -match ' 4 FAIL')
    $null = Run 'deploy.ps1' @{ Enforce = $true };           Check 'second run adds nothing' ($Db.Policy.Count -eq 3 -and $Db.Rule.Count -eq 4)
    $r = Run 'verify.ps1' @{ Enforced = $true };             Check "verify -Enforced when on: $($r.Last)" ($r.Code -eq 0 -and $r.Last -match ' 0 FAIL · 0 WARN')
    $c = Join-Path $s 'config.psd1'; $good = [IO.File]::ReadAllText($c); $broken = $good.Replace("DevicesMode = 'Enable'", "DevicesMode = 'TestWithNotifications'")
    Check 'break-it is a one-line change' ($good -ne $broken)
    [IO.File]::WriteAllText($c, $broken, [Text.Encoding]::UTF8); $null = Run 'deploy.ps1' @{ Enforce = $true; Only = 'Devices' }
    $r = Run 'verify.ps1' @{ Enforced = $true };             Check "break-it: exactly 1 FAIL: $($r.Last)" ($r.Last -match ' 1 FAIL')
    [IO.File]::WriteAllText($c, $good, [Text.Encoding]::UTF8); $null = Run 'deploy.ps1' @{ Enforce = $true; Only = 'Devices' }
    $r = Run 'verify.ps1' @{ Enforced = $true };             Check "restore: $($r.Last)" ($r.Code -eq 0)
    $save = $Db.Rule['T1-18 Formulation leaves the laptop'].EndpointDlpRestrictions
    $Db.Rule['T1-18 Formulation leaves the laptop'].EndpointDlpRestrictions = $save | Where-Object { $_.Setting -ne 'PasteToBrowser' }
    $r = Run 'verify.ps1' @{ Enforced = $true };             Check 'verify catches a missing paste setting' ($r.Last -match ' 1 FAIL')
    $Db.Rule['T1-18 Formulation leaves the laptop'].EndpointDlpRestrictions = ($save | ConvertTo-Json -Depth 6)
    $r = Run 'verify.ps1' @{ Enforced = $true };             Check 'verify can also read settings sent back as JSON' ($r.Code -eq 0)
    $re = @($Db.Sit.Values)[0].Regex; $root = Split-Path $PSScriptRoot
    Check 'the pattern finds 1 code in one-code.txt, 6 in recipe-book.txt' ([regex]::Matches((Get-Content (Join-Path $root 'samples\one-code.txt') -Raw), $re).Count -eq 1 -and [regex]::Matches((Get-Content (Join-Path $root 'samples\recipe-book.txt') -Raw), $re).Count -eq 6)
    $size = Size; $null = Run 'teardown.ps1' @{ WhatIf = $true }; Check 'teardown -WhatIf changes nothing' ((Size) -eq $size)
    $Db.Policy['Somebody else'] = [pscustomobject]@{ Name = 'Somebody else' }
    $null = Run 'teardown.ps1' @{ Confirm = $false };        Check 'teardown removes ours, and only ours' ((Size) -eq 1 -and $Db.Policy['Somebody else'])
    function global:Get-PolicyConfig { [pscustomobject]@{ SiteGroups = '' } }
    $r = Run 'deploy.ps1';                                   Check 'no website group: the rest is built, and deploy says so' ($r.Code -eq 1 -and $Db.Policy['T1-18 Copilot prompts'] -and $Db.Mail.Count -eq 1)
    $r = Run 'verify.ps1';                                   Check 'no website group: verify fails paste and upload only' ($r.Last -match ' 2 FAIL')
    $Db.Rule['T1-18 Formulation leaves the laptop'].EndpointDlpRestrictions = ($save | ConvertTo-Json -Depth 6)
    $r = Run 'deploy.ps1';                                   Check 'group added in the portal: deploy reuses its ID and keeps it' ($r.Code -eq 0 -and (Run 'verify.ps1').Last -match ' 0 FAIL')
    $null = Run 'teardown.ps1' @{ Confirm = $false }; $global:Dry = $true; $keepOme = ${function:global:New-OMEConfiguration}; function global:New-OMEConfiguration { throw 'server side error' }; $r = Run 'deploy.ps1'; ${function:global:New-OMEConfiguration} = $keepOme
    Check 'mail template refused: deploy says so, Copilot still built' ($r.Code -eq 1 -and $Db.Mail.Count -eq 0 -and $Db.Policy['T1-18 Copilot prompts'])
    $global:Dry = $false; $null = Run 'deploy.ps1'; $keep = ${function:global:Set-DlpComplianceRule}
    function global:Set-DlpComplianceRule { throw 'server side error' }
    $Db.Policy.Values | Where-Object Name -like 'T1-18*' | ForEach-Object { $_ | Add-Member NoteProperty DistributionStatus 'Pending' -Force }
    $r = Run 'deploy.ps1'; Check 'policies Pending: warns, carries on, exits 1' ($r.Code -eq 1 -and "$($r.Text)" -match 'Not updated yet' -and $Db.Mail.Count -eq 1)
    $Db.Policy.Values | Where-Object Name -like 'T1-18*' | ForEach-Object { $_.DistributionStatus = 'Success' }
    $stop = $false; try { $null = Run 'deploy.ps1' } catch { $stop = $true }; Check 'any other update error still stops it' $stop
    ${function:global:Set-DlpComplianceRule} = $keep
    $global:Tenant = 'wrong.test'; $stop = $false; try { $null = Run 'deploy.ps1' } catch { $stop = "$_" -match 'different tenant' }; Check 'wrong tenant: stops' $stop
    if ($SyntaxDir) {
        foreach ($cmd in $Used.Keys) {
            $page = [IO.File]::ReadAllText((Join-Path $SyntaxDir "$($cmd.ToLower()).md"))
            $miss = @($Used[$cmd].Keys | Where-Object { $_ -notin 'Name', 'State' -and $page -notmatch "(?m)^### -$_\b" })
            Check "$cmd : $($Used[$cmd].Count) parameters are on Microsoft's page $($miss -join ', ')" (-not $miss.Count)
        }
    }
} finally { Remove-Item $work -Recurse -Force }
"`nfailures: $bad"; if ($bad) { exit 1 }
