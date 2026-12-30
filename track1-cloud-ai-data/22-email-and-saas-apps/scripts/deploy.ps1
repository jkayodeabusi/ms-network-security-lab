<#
.SYNOPSIS
    T1·22 · Builds the lab: test people, mail protection for the finance desk, a practice phish, guest settings, and the
    Conditional Access hook for session policies. Safe to run again.

.DESCRIPTION
    Mail policies apply only to the lab's two groups. Settings that change the WHOLE TENANT need -Enforce.
    -LaunchSimulation sends the practice phish to the finance desk's test mailboxes.
    -EmailOnly redoes Step 2 only (used by break-it.md).
    Roles: Security Administrator, Exchange Administrator, User Administrator, SharePoint Administrator and Conditional Access
    Administrator, or Global Administrator of a dev tenant. Graph scopes are listed in common.ps1.
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch] $Enforce, [switch] $LaunchSimulation, [switch] $EmailOnly)

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
if ($EmailOnly) { Invoke-MailPart -Do Deploy -EmailOnly; return }
Connect-LabGraph -Config $cfg

# ── Setup · Test people, licences, mailboxes, two groups ─────────────────────
Write-Host "`n# Setup · test people" -ForegroundColor Cyan
$skus = @(Get-GraphAll -Path 'v1.0/subscribedSkus')
$sku = $skus | Where-Object { $_.skuPartNumber -eq $cfg.LicenseSku } | Select-Object -First 1
if (-not $sku) { throw "Licence '$($cfg.LicenseSku)' isn't in this tenant. You have: $($skus.skuPartNumber -join ', '). Set LicenseSku in config.local.psd1." }
$need = @(Get-LabPeople | Where-Object { $u = Get-UserByUpn (Get-Upn $_); -not $u -or @($u.assignedLicenses.skuId) -notcontains $sku.skuId }).Count
$free = $sku.prepaidUnits.enabled - $sku.consumedUnits
if ($free -lt $need) { throw "Not enough free $($cfg.LicenseSku) seats: $need needed, $free free." }
foreach ($p in Get-LabPeople) {
    $upn = Get-Upn $p; $u = Get-UserByUpn $upn
    if (-not $u) {
        # Random password, thrown away. To open a mailbox for screenshots, reset it in the admin center.
        $pw = -join ((48..57) + (65..90) + (97..122) + (33, 35, 36, 37, 42) | Get-Random -Count 32 | ForEach-Object { [char]$_ })
        $u = Invoke-Graph -Method POST -Path 'v1.0/users' -What "test user $($p.Alias)" -Body @{
            accountEnabled = $true; displayName = $p.DisplayName; mailNickname = $p.Alias; userPrincipalName = $upn; usageLocation = $cfg.UsageLocation
            passwordProfile = @{ forceChangePasswordNextSignIn = $true; password = $pw } }
        $pw = $null
    }
    if ($u -and @($u.assignedLicenses.skuId) -notcontains $sku.skuId) {
        Invoke-Graph -Method POST -Path "v1.0/users/$($u.id)/assignLicense" -What "licence for $($p.Alias)" -Body @{ addLicenses = @(@{ skuId = $sku.skuId }); removeLicenses = @() } | Out-Null
    }
}

# ── Mailboxes, groups, Steps 1 to 3 · in their own process (mail-part.ps1) ───
$mail = Invoke-MailPart -Do Deploy -Enforce:$Enforce

# ── Step 4 · Alerts, and automated investigation ─────────────────────────────
Write-Step 4 'Alerts and automated investigation'
Write-Portal 'report the test mail, open the investigation, and approve or reject its actions (guide Step 4).'

# ── Step 5 · Practice phish ──────────────────────────────────────────────────
Write-Step 5 'Attack simulation training'
if (-not $LaunchSimulation) { Write-Host '  skipped. Run deploy.ps1 -LaunchSimulation to send it to the two finance test mailboxes.' }
elseif (@(Get-LabSimulations).Count) { Write-Host '  the simulation is already there' }
else {
    $f = [uri]::EscapeDataString("source eq 'global'"); $root = 'v1.0/security/attackSimulation'
    $ready = @(Get-GraphAll -Path "$root/payloads?`$filter=$f" | Where-Object { $_.status -eq 'ready' -and $_.technique -eq 'credentialHarvesting' -and $_.language -like 'en*' })
    $payload = $ready | Where-Object { $_.displayName -eq $cfg.PayloadName } | Select-Object -First 1
    $login   = @(Get-GraphAll -Path "$root/loginPages?`$filter=$f"   | Where-Object { $_.status -eq 'ready' -and $_.language -like 'en*' -and $_.displayName -like $cfg.LoginPageLike } | Sort-Object displayName) | Select-Object -First 1
    $landing = @(Get-GraphAll -Path "$root/landingPages?`$filter=$f" | Where-Object { $_.status -eq 'ready' } | Sort-Object displayName) | Select-Object -First 1
    if (-not $payload -or -not $login -or -not $landing) { throw "Not found, so nothing was sent. Payload: $($payload.displayName). Sign-in page: $($login.displayName). Landing page: $($landing.displayName). Check PayloadName and LoginPageLike in config." }
    Write-Host "  payload: $($payload.displayName) ($($payload.language)), sign-in page: $($login.displayName) ($($login.language))"
    $base = "https://graph.microsoft.com/$root"
    Invoke-Graph -Method POST -Path "$root/simulations" -What $script:SimName -Body @{
        displayName = $script:SimName; attackTechnique = 'credentialHarvesting'; status = 'scheduled'; durationInDays = $cfg.SimulationDays
        createdBy = @{ email = $cfg.OperatorUpn }
        'payload@odata.bind' = "$base/payloads/$($payload.id)"; 'loginPage@odata.bind' = "$base/loginPages/$($login.id)"; 'landingPage@odata.bind' = "$base/landingPages/$($landing.id)"
        includedAccountTarget = @{ '@odata.type' = '#microsoft.graph.addressBookAccountTargetContent'; type = 'addressBook'; accountTargetEmails = @($cfg.Finance | ForEach-Object { Get-Upn $_ }) }
        trainingSetting = @{ settingType = 'noTraining' }
        endUserNotificationSetting = @{ notificationPreference = 'microsoft'; settingType = 'noNotification' }
    } | Out-Null
    if (-not $WhatIfPreference) {
        # Microsoft builds it in the background. Seen live: a minute or more before it's listed. Wait, so a second run can't send it twice.
        for ($i = 0; -not @(Get-LabSimulations).Count -and $i -lt 12; $i++) { Write-Host '  waiting for it to be listed...'; Start-Sleep -Seconds 15 }
        if (-not @(Get-LabSimulations).Count) { Write-Warning 'Accepted, but not listed after 3 minutes. Look in the portal before you send it again.' }
    }
}

# ── Step 6 · Guests and sharing (whole tenant) ───────────────────────────────
Write-Step 6 'Guest and external access'
$spo = Invoke-Graph -Method GET -Path 'v1.0/admin/sharepoint/settings'
$auth = Invoke-Graph -Method GET -Path 'v1.0/policies/authorizationPolicy'
Write-Host "  now: sharing = $($spo.sharingCapability), guest invites = $($auth.allowInvitesFrom), Safe Attachments for SharePoint and Teams = $($mail.safeFiles)"
if (-not $Enforce) { Write-Host '  left as they are: these change the whole tenant. Run deploy.ps1 -Enforce to set them.' }
else {
    if (-not (Test-Path $script:Snapshot) -and -not $WhatIfPreference) {
        @{ sharingCapability = "$($spo.sharingCapability)"; allowInvitesFrom = "$($auth.allowInvitesFrom)" } | ConvertTo-Json | Set-Content -Path $script:Snapshot -Encoding UTF8
    }
    # Never loosen a tenant that is already tighter than the lab.
    if ($spo.sharingCapability -eq 'externalUserAndGuestSharing') { Invoke-Graph -Method PATCH -Path 'v1.0/admin/sharepoint/settings' -What 'SharePoint sharing' -Body @{ sharingCapability = $cfg.SharingCapability } | Out-Null }
    if ($auth.allowInvitesFrom -in 'everyone', 'adminsGuestInvitersAndAllMembers') { Invoke-Graph -Method PATCH -Path 'v1.0/policies/authorizationPolicy' -What 'who may invite guests' -Body @{ allowInvitesFrom = $cfg.AllowInvitesFrom } | Out-Null }
}
Write-Portal 'Teams external access (guide Step 6). It has a cmdlet, but it needs the MicrosoftTeams module, which this lab does not install.'

# ── Steps 7 and 8 · Find the apps, then decide ───────────────────────────────
Write-Step 7 'Cloud discovery'
Write-Portal 'make a sample log with make-sample-log.ps1, then upload it as a snapshot report (guide Step 7).'
Write-Step 8 'Sanction or unsanction'
Write-Portal 'tag the apps in the Cloud app catalog (guide Step 8).'

# ── Step 9 · Session control ─────────────────────────────────────────────────
Write-Step 9 'Session control (report-only)'
if (Get-LabCa) { Write-Host '  the Conditional Access policy is already there' }
else {
    $gid = $mail.officeGroupId
    if (-not $gid -and -not $WhatIfPreference) { throw 'The office staff group has no Entra object ID yet. Wait a few minutes and run deploy.ps1 again.' }
    Invoke-Graph -Method POST -Path 'v1.0/identity/conditionalAccess/policies' -What $script:CaName -Body @{
        displayName = $script:CaName; state = 'enabledForReportingButNotEnforced'
        conditions = @{ clientAppTypes = @('browser'); users = @{ includeGroups = @("$gid") }; applications = @{ includeApplications = @($script:SpoAppId) } }
        sessionControls = @{ cloudAppSecurity = @{ isEnabled = $true; cloudAppSecurityType = 'mcasConfigured' } }
    } | Out-Null
}
Write-Portal 'create the session policy in Defender (guide Step 9). While Conditional Access is report-only, no session is sent there.'
Write-Host "`nNext: .\verify.ps1"
