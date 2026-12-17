<#
.SYNOPSIS
    T1·01 · Removes everything the lab created and puts the authentication-method settings back as they were.
.DESCRIPTION
    - Deletes the T1-01 CA policies, the compliance policy, the pilot test users and the two T1-01 groups.
    - Restores the method settings from state/authmethods-before.json.
    - Deletes the (empty) deployment resource group.
    It never touches your break-glass accounts. It asks before each delete. Use -WhatIf first.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg -ExtraScopes 'Group.ReadWrite.All'   # groups come from Graph Bicep; deleting them needs write
$p = $cfg.Prefix

# CA policies (Steps 8-13): every policy whose name starts with the prefix, on v1.0 and beta.
foreach ($api in 'v1.0', 'beta') {
    $all = @((Invoke-Graph -Method GET -Path "$api/identity/conditionalAccess/policies").value)
    foreach ($pol in $all | Where-Object { $_.displayName -like "$p *" }) {
        Invoke-Graph -Method DELETE -Path "$api/identity/conditionalAccess/policies/$($pol.id)" -What "CA policy '$($pol.displayName)'" | Out-Null
    }
}

# Named location (Step 13), only after the CA policy that references it is gone
foreach ($nl in @((Invoke-Graph -Method GET -Path 'v1.0/identity/conditionalAccess/namedLocations').value) | Where-Object { $_.displayName -like "$p *" }) {
    # Graph refuses to delete a location marked Trusted (error 1177): unmark it first.
    if ($nl.isTrusted) {
        Invoke-Graph -Method PATCH -Path "v1.0/identity/conditionalAccess/namedLocations/$($nl.id)" -What "unmark trusted '$($nl.displayName)'" `
            -Body @{ '@odata.type' = '#microsoft.graph.ipNamedLocation'; isTrusted = $false } | Out-Null
    }
    Invoke-Graph -Method DELETE -Path "v1.0/identity/conditionalAccess/namedLocations/$($nl.id)" -What "named location '$($nl.displayName)'" | Out-Null
}

# Compliance policy (Step 7)
$cpName = "$p Windows compliance (claims)"
$f = [uri]::EscapeDataString("displayName eq '$cpName'")
foreach ($cp in @((Invoke-Graph -Method GET -Path "v1.0/deviceManagement/deviceCompliancePolicies?`$filter=$f").value)) {
    Invoke-Graph -Method DELETE -Path "v1.0/deviceManagement/deviceCompliancePolicies/$($cp.id)" -What "compliance policy '$cpName'" | Out-Null
}

# Authentication methods (Steps 2-4): restore includeTargets / excludeTargets / state from the snapshot.
$snapPath = Join-Path $script:StateDir 'authmethods-before.json'
if (Test-Path $snapPath) {
    $snap = Get-Content $snapPath -Raw | ConvertFrom-Json
    foreach ($c in @($snap.authenticationMethodConfigurations)) {
        if ($c.'@odata.type' -notin '#microsoft.graph.fido2AuthenticationMethodConfiguration',
            '#microsoft.graph.temporaryAccessPassAuthenticationMethodConfiguration',
            '#microsoft.graph.smsAuthenticationMethodConfiguration',
            '#microsoft.graph.voiceAuthenticationMethodConfiguration') { continue }
        $body = @{ '@odata.type' = $c.'@odata.type'; state = $c.state; excludeTargets = @($c.excludeTargets | Where-Object { $_ } | ForEach-Object { @{ targetType = $_.targetType; id = $_.id } }) }
        if ($c.PSObject.Properties.Name -contains 'includeTargets') {
            $body.includeTargets = @($c.includeTargets | Where-Object { $_ } | ForEach-Object { @{ targetType = $_.targetType; id = $_.id; isRegistrationRequired = [bool]$_.isRegistrationRequired } })
        }
        Invoke-Graph -Method PATCH -Path "v1.0/policies/authenticationMethodsPolicy/authenticationMethodConfigurations/$($c.id)" `
            -What "restore method '$($c.id)'" -Body $body | Out-Null
    }
} else { Write-Warning "No snapshot at $snapPath. Restore the methods by hand (guide, Teardown)." }

# Pilot test users (Step 1). Break-glass accounts are never touched.
foreach ($u in $cfg.PilotUsers) {
    $upn = "$($u.Alias)@$($cfg.UpnSuffix)"
    $usr = Get-UserByUpn -Upn $upn
    if ($usr) { Invoke-Graph -Method DELETE -Path "v1.0/users/$($usr.id)" -What "test user $upn" | Out-Null }
}

# Groups (Step 1). Graph Bicep resources are NOT removed when the resource group is deleted, so delete them here.
foreach ($n in "$p Claims pilot", "$p Break-glass (CA exclusion)") {
    $g = Get-GroupByName -DisplayName $n
    if ($g) { Invoke-Graph -Method DELETE -Path "v1.0/groups/$($g.id)" -What "group '$n'" | Out-Null }
}

# The empty deployment resource group
if ($PSCmdlet.ShouldProcess("resource group $($cfg.ResourceGroup)", 'DELETE')) {
    az account set --subscription $cfg.SubscriptionId | Out-Null
    az group delete --name $cfg.ResourceGroup --yes --no-wait --only-show-errors
}
Write-Host "`nTeardown done. Deleted users and groups stay in the Entra recycle bin for 30 days. Check Steps 5, 6 and 14 by hand." -ForegroundColor Green
