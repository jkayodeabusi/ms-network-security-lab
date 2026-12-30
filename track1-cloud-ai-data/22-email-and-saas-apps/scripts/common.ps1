# T1·22 · shared helpers, dot-sourced by every script in this folder.
# Mail policies go through Exchange Online PowerShell. Everything else goes to Microsoft Graph.

$ErrorActionPreference = 'Stop'
$script:LabRoot  = Split-Path -Parent $PSScriptRoot
$script:StateDir = Join-Path $script:LabRoot 'state'            # run-time outputs (git-ignored)
$script:Snapshot = Join-Path $script:StateDir 'tenant-before.json'        # old whole-tenant settings (Graph)
$script:MailSnapshot = Join-Path $script:StateDir 'mail-before.json'      # old whole-tenant setting (Exchange Online)
$script:MailFile = Join-Path $script:StateDir 'mail.json'                 # what the mail part read
$script:FinanceGroup = 'T1-22 Finance desk'
$script:OfficeGroup  = 'T1-22 Office staff'
$script:FinanceAlias = 't122.financedesk'
$script:OfficeAlias  = 't122.officestaff'
$script:PhishName    = 'T1-22 Protect the CFO'
$script:LinksName    = 'T1-22 Safe Links'
$script:FilesName    = 'T1-22 Safe Attachments'
$script:SimName      = 'T1-22 Practice invoice phish'
$script:CaName       = 'T1-22 Send SharePoint browser sessions to Defender for Cloud Apps'
$script:PresetName   = 'Standard Preset Security Policy'        # Microsoft's fixed name
$script:SpoAppId     = '00000003-0000-0ff1-ce00-000000000000'   # Office 365 SharePoint Online, the same in every tenant

function Import-LabConfig {
    $cfg = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot 'config.psd1')
    $local = Join-Path $PSScriptRoot 'config.local.psd1'
    if (Test-Path $local) { $o = Import-PowerShellDataFile -Path $local; foreach ($k in $o.Keys) { $cfg[$k] = $o[$k] } }
    if ($cfg.TenantId -like 'YOUR-*' -or $cfg.UpnSuffix -like 'YOUR-*' -or $cfg.OperatorUpn -like 'YOUR-*') {
        throw 'config: set TenantId, UpnSuffix and OperatorUpn in config.local.psd1 (dev or trial tenant).'
    }
    if (-not (Test-Path $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -WhatIf:$false | Out-Null }
    return $cfg
}

function Connect-LabMail {
    # Exchange role needed: Security Administrator for the policies, plus Exchange Administrator for the two groups.
    # Never in the same process as Connect-LabGraph. See Invoke-MailPart.
    param([Parameter(Mandatory)] $Config)
    Connect-ExchangeOnline -UserPrincipalName $Config.OperatorUpn -DisableWAM -ShowBanner:$false
    if (@(Get-ConnectionInformation | Where-Object { $_.State -eq 'Connected' -and "$($_.TenantID)" -ne $Config.TenantId }).Count) {
        Disconnect-ExchangeOnline -Confirm:$false; throw 'Exchange Online: signed in to a different tenant from the one in config. Stopped.'
    }
}

function Connect-LabGraph {
    param([Parameter(Mandatory)] $Config, [switch] $ReadOnly)
    $scopes = if ($ReadOnly) {
        @('User.Read.All', 'Policy.Read.All', 'AttackSimulation.Read.All', 'SharePointTenantSettings.Read.All')
    } else {
        @('User.ReadWrite.All',                       # test people
          'LicenseAssignment.ReadWrite.All',          # a mailbox needs a licence
          'Organization.Read.All',                    # which licences you have
          'AttackSimulation.ReadWrite.All',           # Step 5
          'SharePointTenantSettings.ReadWrite.All',   # Step 6, sharing
          'Policy.ReadWrite.Authorization',           # Step 6, who may invite guests
          'Policy.Read.All', 'Policy.ReadWrite.ConditionalAccess', 'Application.Read.All')   # Step 9
    }
    Connect-MgGraph -TenantId $Config.TenantId -Scopes $scopes -NoWelcome
    $ctx = Get-MgContext
    if ($ctx.TenantId -ne $Config.TenantId) { Disconnect-MgGraph | Out-Null; throw 'Graph: signed in to a different tenant from the one in config. Stopped.' }
    if ($ctx.Account -ne $Config.OperatorUpn) { Disconnect-MgGraph | Out-Null; throw 'Graph: signed in with a different account from OperatorUpn in config. Stopped.' }
}

function Invoke-MailPart {
    # Graph and Exchange Online ship different versions of one sign-in library, and Windows PowerShell can load only one of them.
    # So everything that talks to Exchange Online runs in its own PowerShell process and hands its answer back in a file.
    param([Parameter(Mandatory)] [ValidateSet('Deploy', 'Read', 'Remove')] [string] $Do, [switch] $Enforce, [switch] $EmailOnly)
    if (Test-Path $script:MailFile) { Remove-Item $script:MailFile -WhatIf:$false -Confirm:$false }   # never read an old answer
    $a = @('-NoProfile', '-File', (Join-Path $PSScriptRoot 'mail-part.ps1'), '-Do', $Do)
    if ($WhatIfPreference) { $a += '-WhatIf' }
    if ($Enforce) { $a += '-Enforce' }
    if ($EmailOnly) { $a += '-EmailOnly' }
    & powershell.exe @a | Out-Host
    if ($LASTEXITCODE) { throw "The mail part ($Do) failed. Its message is above." }
    if (-not $EmailOnly) { return Get-Content $script:MailFile -Raw -Encoding UTF8 | ConvertFrom-Json }
}

function Invoke-Graph {
    # One wrapper for every Graph call. Writes go through -WhatIf / ShouldProcess.
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [ValidateSet('GET', 'POST', 'PATCH', 'DELETE')] [string] $Method, [Parameter(Mandatory)] [string] $Path, $Body, [string] $What = $Path)
    $req = @{ Method = $Method; Uri = "https://graph.microsoft.com/$Path"; OutputType = 'PSObject' }
    if ($null -ne $Body) { $req.Body = ($Body | ConvertTo-Json -Depth 20); $req.ContentType = 'application/json' }
    if ($Method -ne 'GET' -and -not $PSCmdlet.ShouldProcess($What, $Method)) { return }
    try { return Invoke-MgGraphRequest @req }
    catch {
        $detail = if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $_.ErrorDetails.Message } else { $_.Exception.Message }
        throw "$Method $Path failed: $detail"
    }
}

function Get-GraphAll {
    param([Parameter(Mandatory)] [string] $Path)
    while ($Path) {
        $page = Invoke-Graph -Method GET -Path $Path
        foreach ($item in $page.value) { $item }
        $Path = if ($page.'@odata.nextLink') { $page.'@odata.nextLink' -replace '^https://graph\.microsoft\.com/', '' } else { $null }
    }
}

function Invoke-Change {
    # The same -WhatIf guard for Exchange cmdlets. They live in a module, so they don't inherit -WhatIf from this script.
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [string] $What, [Parameter(Mandatory)] [scriptblock] $Do)
    if ($PSCmdlet.ShouldProcess($What, 'Change')) { & $Do | Out-Null; Write-Host "  done: $What" }
}

function Get-Upn { param([Parameter(Mandatory)] $Person) return "$($Person.Alias)@$($cfg.UpnSuffix)" }
function Get-LabPeople { return @($cfg.Cfo) + @($cfg.Finance) + @($cfg.Office) }
function Get-UserByUpn {
    param([Parameter(Mandatory)] [string] $Upn)
    try { return Invoke-Graph -Method GET -Path ("v1.0/users/{0}?`$select=id,userPrincipalName,displayName,assignedLicenses" -f [uri]::EscapeDataString($Upn)) }
    catch { if ("$_" -match '404|NotFound|does not exist') { return $null } else { throw } }
}
function Get-ByName {
    # An object by its exact name, or nothing. Listing first means "not there" is an answer, and a real error is still an error.
    param([Parameter(Mandatory)] [string] $Cmdlet, [Parameter(Mandatory)] [string] $Name)
    return @(& $Cmdlet | Where-Object { $_.Name -eq $Name }) | Select-Object -First 1
}
function Get-LabGroup { param([string] $Alias) return @(Get-DistributionGroup -ResultSize Unlimited | Where-Object { $_.Alias -eq $Alias }) | Select-Object -First 1 }
function Get-LabCa { return @(Get-GraphAll -Path 'v1.0/identity/conditionalAccess/policies' | Where-Object { $_.displayName -eq $script:CaName }) | Select-Object -First 1 }
function Get-LabSimulations { return @(Get-GraphAll -Path 'v1.0/security/attackSimulation/simulations' | Where-Object { $_.displayName -eq $script:SimName }) }

function Get-PresetRules {
    # The two halves of the Standard preset. Empty until someone turns the preset on in the portal for the first time.
    return @(@(Get-EOPProtectionPolicyRule) + @(Get-ATPProtectionPolicyRule) | Where-Object { $_ -and $_.Name -eq $script:PresetName })
}
function Test-PresetCovers {
    # Does a preset rule reach this group? Presets always win over custom policies. No filter at all = everyone.
    param([Parameter(Mandatory)] $Rule, [Parameter(Mandatory)] [string] $GroupAddress, [string] $GroupName, [string[]] $Members)
    $not = @($Rule.ExceptIfSentToMemberOf | ForEach-Object { "$_" })
    if ($not -contains $GroupAddress -or $not -contains $GroupName) { return $false }
    $to = @($Rule.SentTo | Where-Object { $_ } | ForEach-Object { "$_" }); $of = @($Rule.SentToMemberOf | Where-Object { $_ } | ForEach-Object { "$_" }); $dom = @($Rule.RecipientDomainIs | Where-Object { $_ } | ForEach-Object { "$_" })
    if (-not $to -and -not $of -and -not $dom) { return $true }
    return ($of -contains $GroupAddress -or $of -contains $GroupName -or $dom -contains $cfg.UpnSuffix -or @($to | Where-Object { $Members -contains $_ }).Count -gt 0)
}

function Write-Step { param([int] $N, [string] $Text) Write-Host ("`n# Step {0} · {1}" -f $N, $Text) -ForegroundColor Cyan }
function Write-Portal { param([string] $Text) Write-Host "  PORTAL ONLY: $Text" -ForegroundColor Yellow }
