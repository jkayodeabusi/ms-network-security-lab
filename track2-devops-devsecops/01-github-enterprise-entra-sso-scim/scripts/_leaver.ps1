# T2·01 Step 9 · the comparison itself, with no network calls, so tests/run-offline.ps1 can prove it on fixtures.
function Compare-Roster {
    <# Roster: objects with github_login, upn, account_enabled. Members: logins with live org access.
       Credentials: objects with login, credential_type (GHEC + SAML only; pass @() without it).
       Returns one row per person whose GitHub access disagrees with Entra. #>
    param([object[]] $Roster, [string[]] $Members, [object[]] $Credentials = @())
    $byLogin = @{}
    foreach ($r in $Roster) { if ($r.github_login) { $byLogin[$r.github_login.ToLowerInvariant()] = $r } }
    foreach ($m in @($Members | Where-Object { $_ })) {
        $p = $byLogin[$m.ToLowerInvariant()]
        $creds = @($Credentials | Where-Object { $_ -and $_.login -eq $m })
        $finding = $null
        if (-not $p) { $finding = 'UNKNOWN-MEMBER' }                                          # nobody in Entra owns this account
        elseif ("$($p.account_enabled)" -ne 'True') { $finding = 'LEAVER-STILL-HAS-ACCESS' }  # disabled in Entra, live in GitHub
        if ($finding) {
            [pscustomobject]@{ Login = $m; Finding = $finding; Credentials = $creds.Count
                               Types = (@($creds | ForEach-Object { $_.credential_type }) | Sort-Object -Unique) -join ', ' }
        }
    }
}
