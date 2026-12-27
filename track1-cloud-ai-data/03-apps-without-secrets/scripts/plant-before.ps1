<#
.SYNOPSIS
    T1·03 · Builds the "before" state in a DEV tenant: Wrenfield Payroll on the day of the incident.

.DESCRIPTION
    - Three test users, with random passwords that are thrown away.
    - A SIMULATED "AI Mail Assistant": an app registration with no code, no server and no credential. It can't read mail.
      Each test user gets the delegated grant that Entra stores when someone clicks Accept.
      The grant is written by an admin through Bicep. It does NOT go through the consent screen, so it doesn't prove that
      your user consent setting would have allowed it. Guide Step 3 shows the real consent screen.
    - The payroll sync app with one client secret. The secret's value is dropped at once: nobody ever sees it.

.EXAMPLE
    .\plant-before.ps1 -WhatIf
    .\plant-before.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param()

. (Join-Path $PSScriptRoot 'common.ps1')
$cfg = Import-LabConfig
Connect-LabGraph -Config $cfg
az account set --subscription $cfg.SubscriptionId | Out-Null

Write-Step 0 'The before state: test users, a simulated AI app with mail grants, an app with a client secret'
foreach ($u in $cfg.TestUsers) {
    $upn = "$($u.Alias)@$($cfg.UpnSuffix)"
    if (-not (Get-UserByUpn -Upn $upn)) {
        $pw = -join ((48..57) + (65..90) + (97..122) + (33, 35, 36, 37, 42) | Get-Random -Count 32 | ForEach-Object { [char]$_ })
        Invoke-Graph -Method POST -Path 'v1.0/users' -What "user $upn" -Body @{
            accountEnabled = $true; displayName = $u.DisplayName; mailNickname = $u.Alias; userPrincipalName = $upn
            usageLocation = $cfg.UsageLocation; passwordProfile = @{ forceChangePasswordNextSignIn = $true; password = $pw }
        } | Out-Null
        $pw = $null
    }
}

$paramsFile = Join-Path $script:StateDir 'before.parameters.json'
@{
    '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'
    parameters = @{ prefix = @{ value = $cfg.Prefix }
                    victimUpns = @{ value = @($cfg.TestUsers | ForEach-Object { "$($_.Alias)@$($cfg.UpnSuffix)" }) } }
} | ConvertTo-Json -Depth 10 | Set-Content -Path $paramsFile -Encoding UTF8 -WhatIf:$false

if ($PSCmdlet.ShouldProcess("simulated AI app, $($cfg.TestUsers.Count) mail grants, payroll sync app", 'deploy')) {
    az group create --name $cfg.ResourceGroup --location $cfg.Location --only-show-errors | Out-Null
    # New Entra objects take a moment to replicate, so a first run can say NotFound. Create-or-update makes a retry safe.
    for ($try = 1; $try -le 4; $try++) {
        $out = az deployment group create --resource-group $cfg.ResourceGroup --name 't103-before' `
            --template-file (Join-Path $script:LabRoot 'bicep/before.bicep') --parameters "@$paramsFile" --query 'properties.outputs' --output json --only-show-errors
        if ($LASTEXITCODE -eq 0 -and $out) { break }
        if ($try -eq 4) { throw 'Bicep deployment failed. See the az output above.' }
        Write-Warning "Attempt $try failed. NotFound = Entra replication. Retrying in 30 s..."; Start-Sleep -Seconds 30
    }
}

$app = Get-ByName -Type applications -DisplayName "$($cfg.Prefix) $script:SyncAppName"
if ($app -and @($app.passwordCredentials).Count -eq 0) {
    if ($PSCmdlet.ShouldProcess("a client secret on '$($app.displayName)' (value thrown away)", 'add')) {
        try {
            Invoke-Graph -Method POST -Path "v1.0/applications/$($app.id)/addPassword" -Body @{
                passwordCredential = @{ displayName = 'pasted into appsettings.json'; endDateTime = (Get-Date).ToUniversalTime().AddYears(2).ToString('s') + 'Z' } } -Confirm:$false | Out-Null
        } catch {
            if ("$_" -match 'policy|CredentialInvalid|not allowed') { Write-Warning 'Entra refused the secret: an app management policy already blocks it. Good news, so the lab carries on without one.' } else { throw }
        }
    }
}
Write-Host "`nThe before state is ready. Now find it: .\review-grants.ps1"
